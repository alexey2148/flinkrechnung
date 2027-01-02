import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:sqflite/sqflite.dart';

import '../database/app_database.dart';
import '../models/company_profile.dart';
import '../models/invoice.dart';
import '../models/invoice_item.dart';

/// Thrown when attempting to modify or delete a finalized invoice.
class InvoiceLockedException implements Exception {
  InvoiceLockedException(this.message);

  final String message;

  @override
  String toString() => 'InvoiceLockedException: $message';
}

/// Repository for invoices including atomic numbering and immutability guards.
class InvoiceRepository {
  InvoiceRepository(this._appDatabase);

  final AppDatabase _appDatabase;

  Future<List<Invoice>> listInvoices({InvoiceStatus? status}) async {
    final db = await _appDatabase.database;
    final rows = await db.query(
      'invoices',
      where: status == null ? null : 'status = ?',
      whereArgs: status == null ? null : [status.dbValue],
      orderBy: 'issue_date DESC, id DESC',
    );

    final invoices = <Invoice>[];
    for (final row in rows) {
      final id = row['id']! as int;
      final items = await _loadItems(db, id);
      invoices.add(Invoice.fromMap(row, items: items));
    }
    return invoices;
  }

  Future<Invoice?> getById(int id) async {
    final db = await _appDatabase.database;
    return _loadInvoice(db, id);
  }

  /// Creates a new invoice draft (without assigning a final invoice number).
  Future<Invoice> createDraft(Invoice draft) async {
    final db = await _appDatabase.database;
    final now = DateTime.now();

    return db.transaction((txn) async {
      final toInsert = draft.copyWith(
        clearInvoiceNumber: true,
        status: InvoiceStatus.draft,
        createdAt: now,
        updatedAt: now,
      );
      final invoiceId = await txn.insert('invoices', toInsert.toMap());
      final savedItems = await _replaceItems(txn, invoiceId, draft.items);
      return toInsert.copyWith(id: invoiceId, items: savedItems);
    });
  }

  /// Updates an existing draft. Finalized invoices are locked.
  Future<Invoice> updateDraft(Invoice draft) async {
    final invoiceId = draft.id;
    if (invoiceId == null) {
      throw ArgumentError('Rechnung ohne ID kann nicht aktualisiert werden.');
    }

    final db = await _appDatabase.database;
    return db.transaction((txn) async {
      final existing = await _loadInvoice(txn, invoiceId);
      if (existing == null) {
        throw StateError('Rechnung #$invoiceId wurde nicht gefunden.');
      }
      if (existing.isLocked) {
        throw InvoiceLockedException(
          'Rechnung ${existing.invoiceNumber ?? invoiceId} ist bereits finalisiert und gesperrt.',
        );
      }

      final updated = draft.copyWith(
        clearInvoiceNumber: true,
        status: InvoiceStatus.draft,
        createdAt: existing.createdAt,
        updatedAt: DateTime.now(),
      );
      await txn.update(
        'invoices',
        updated.toMap(),
        where: 'id = ?',
        whereArgs: [invoiceId],
      );
      final savedItems = await _replaceItems(txn, invoiceId, draft.items);
      return updated.copyWith(items: savedItems);
    });
  }

  /// Atomically finalizes a draft, assigns a unique sequential invoice number,
  /// and increments the counter in the company profile.
  Future<Invoice> finalizeInvoice(
    int invoiceId, {
    DateTime? finalizedAt,
  }) async {
    final db = await _appDatabase.database;
    final now = finalizedAt ?? DateTime.now();

    return db.transaction((txn) async {
      final existing = await _loadInvoice(txn, invoiceId);
      if (existing == null) {
        throw StateError('Rechnung #$invoiceId wurde nicht gefunden.');
      }
      if (existing.isLocked) {
        throw InvoiceLockedException(
          'Rechnung ${existing.invoiceNumber ?? invoiceId} wurde bereits finalisiert.',
        );
      }
      if (existing.items.isEmpty) {
        throw ArgumentError(
          'Eine Rechnung benötigt mindestens eine Position zur Finalisierung.',
        );
      }

      final profileRows = await txn.query(
        'company_profile',
        where: 'id = ?',
        whereArgs: [1],
        limit: 1,
      );
      final profile = profileRows.isEmpty
          ? const CompanyProfile(companyName: '')
          : CompanyProfile.fromMap(profileRows.first);

      var candidateSeq =
          profile.nextInvoiceNumber < 1 ? 1 : profile.nextInvoiceNumber;
      late String assignedNumber;
      while (true) {
        assignedNumber = profile.formatInvoiceNumber(
          candidateSeq,
          date: existing.issueDate,
        );
        final collision = await txn.query(
          'invoices',
          columns: ['id'],
          where: 'invoice_number = ?',
          whereArgs: [assignedNumber],
          limit: 1,
        );
        if (collision.isEmpty) {
          break;
        }
        candidateSeq++;
      }

      final finalized = existing.copyWith(
        invoiceNumber: assignedNumber,
        status: InvoiceStatus.finalized,
        isSmallBusinessSnapshot: profile.isSmallBusiness,
        smallBusinessNoticeSnapshot:
            profile.isSmallBusiness ? profile.smallBusinessNotice : '',
        pricesIncludeVatSnapshot: profile.pricesIncludeVat,
        finalizedAt: now,
        updatedAt: now,
      );

      await txn.update(
        'invoices',
        finalized.toMap(),
        where: 'id = ?',
        whereArgs: [invoiceId],
      );

      await txn.update(
        'company_profile',
        {'next_invoice_number': candidateSeq + 1},
        where: 'id = ?',
        whereArgs: [1],
      );

      final counterRows = await txn.query(
        'app_settings',
        where: 'key = ?',
        whereArgs: ['finalized_since_backup'],
        limit: 1,
      );
      final currentCount = counterRows.isEmpty
          ? 0
          : (int.tryParse(counterRows.first['value'] as String? ?? '0') ?? 0);
      await txn.insert(
        'app_settings',
        {
          'key': 'finalized_since_backup',
          'value': (currentCount + 1).toString(),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

      return finalized;
    });
  }

  /// Finds the linked credit note / cancellation invoice for a cancelled invoice.
  Future<Invoice?> findCreditNoteForInvoice(int invoiceId) async {
    final db = await _appDatabase.database;
    final rows = await db.query(
      'invoices',
      where: 'reference_invoice_id = ? AND document_type = ?',
      whereArgs: [invoiceId, InvoiceDocumentType.creditNote.dbValue],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final creditId = rows.first['id']! as int;
    final items = await _loadItems(db, creditId);
    return Invoice.fromMap(rows.first, items: items);
  }

  /// Atomically cancels a finalized invoice and automatically creates a linked
  /// credit note (`GS-...`) with negated line items.
  Future<({Invoice cancelledInvoice, Invoice creditNote})>
      cancelInvoiceWithCreditNote(
    int invoiceId, {
    DateTime? cancelledAt,
  }) async {
    final db = await _appDatabase.database;
    final now = cancelledAt ?? DateTime.now();

    return db.transaction((txn) async {
      final existing = await _loadInvoice(txn, invoiceId);
      if (existing == null) {
        throw StateError('Rechnung #$invoiceId wurde nicht gefunden.');
      }
      if (!existing.isLocked) {
        throw StateError(
          'Ein Entwurf muss nicht storniert werden und kann direkt gelöscht werden.',
        );
      }
      if (existing.isCreditNote) {
        throw InvoiceLockedException(
          'Eine Gutschrift kann nicht erneut storniert werden.',
        );
      }

      // Prevent duplicate credit notes for the same invoice.
      final existingCreditRows = await txn.query(
        'invoices',
        where: 'reference_invoice_id = ? AND document_type = ?',
        whereArgs: [invoiceId, InvoiceDocumentType.creditNote.dbValue],
        limit: 1,
      );
      if (existingCreditRows.isNotEmpty) {
        final creditId = existingCreditRows.first['id']! as int;
        final creditItems = await _loadItems(txn, creditId);
        return (
          cancelledInvoice: existing,
          creditNote:
              Invoice.fromMap(existingCreditRows.first, items: creditItems),
        );
      }

      final profileRows = await txn.query(
        'company_profile',
        where: 'id = ?',
        whereArgs: [1],
        limit: 1,
      );
      final profile = profileRows.isEmpty
          ? const CompanyProfile(companyName: '')
          : CompanyProfile.fromMap(profileRows.first);

      // Dedicated sequential numbering series for credit notes (`GS-`).
      final creditCountRows = await txn.rawQuery(
        'SELECT COUNT(*) AS cnt FROM invoices WHERE document_type = ?',
        [InvoiceDocumentType.creditNote.dbValue],
      );
      var candidateSeq =
          ((creditCountRows.first['cnt'] as int?) ?? 0) + 1;
      late String assignedCreditNumber;
      while (true) {
        final padded =
            candidateSeq.toString().padLeft(profile.invoiceNumberPadding, '0');
        assignedCreditNumber = profile.includeYearInNumber
            ? 'GS-${now.year}-$padded'
            : 'GS-$padded';
        final collision = await txn.query(
          'invoices',
          columns: ['id'],
          where: 'invoice_number = ?',
          whereArgs: [assignedCreditNumber],
          limit: 1,
        );
        if (collision.isEmpty) {
          break;
        }
        candidateSeq++;
      }

      // Mark the original invoice as cancelled.
      final cancelledInvoice = existing.copyWith(
        status: InvoiceStatus.cancelled,
        updatedAt: now,
      );
      await txn.update(
        'invoices',
        {
          'status': InvoiceStatus.cancelled.dbValue,
          'updated_at': now.toIso8601String(),
        },
        where: 'id = ?',
        whereArgs: [invoiceId],
      );

      final refNr = existing.invoiceNumber ?? '#$invoiceId';
      final isEn = existing.language.code == 'en';
      final introText = isEn
          ? 'this credit note cancels our invoice no. $refNr. The following items are credited:'
          : 'hiermit stornieren wir unsere Rechnung Nr. $refNr und schreiben Ihnen folgende Positionen gut:';

      final creditDraft = Invoice(
        invoiceNumber: assignedCreditNumber,
        documentType: InvoiceDocumentType.creditNote,
        referenceInvoiceId: existing.id,
        referenceInvoiceNumber: existing.invoiceNumber,
        clientId: existing.clientId,
        clientNameSnapshot: existing.clientNameSnapshot,
        clientSalutationSnapshot: existing.clientSalutationSnapshot,
        clientAddressSnapshot: existing.clientAddressSnapshot,
        clientEmailSnapshot: existing.clientEmailSnapshot,
        isSmallBusinessSnapshot: existing.isSmallBusinessSnapshot,
        smallBusinessNoticeSnapshot: existing.smallBusinessNoticeSnapshot,
        pricesIncludeVatSnapshot: existing.pricesIncludeVatSnapshot,
        issueDate: now,
        serviceDateFrom: existing.serviceDateFrom,
        serviceDateTo: existing.serviceDateTo,
        dueDate: now,
        status: InvoiceStatus.finalized,
        language: existing.language,
        introText: introText,
        outroText: existing.outroText,
        createdAt: now,
        updatedAt: now,
        finalizedAt: now,
      );

      final creditId = await txn.insert('invoices', creditDraft.toMap());
      final negatedItems = existing.items
          .map(
            (item) => item.copyWith(
              invoiceId: creditId,
              unitPriceCents: -item.unitPriceCents,
            ),
          )
          .toList();
      final savedCreditItems = await _replaceItems(txn, creditId, negatedItems);

      // Increment the backup reminder counter.
      final counterRows = await txn.query(
        'app_settings',
        where: 'key = ?',
        whereArgs: ['finalized_since_backup'],
        limit: 1,
      );
      final currentCount = counterRows.isEmpty
          ? 0
          : (int.tryParse(counterRows.first['value'] as String? ?? '0') ?? 0);
      await txn.insert(
        'app_settings',
        {
          'key': 'finalized_since_backup',
          'value': (currentCount + 1).toString(),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

      return (
        cancelledInvoice: cancelledInvoice,
        creditNote: creditDraft.copyWith(id: creditId, items: savedCreditItems),
      );
    });
  }

  /// Updates the status of a finalized invoice (e.g. Sent / Paid / Cancelled).
  Future<Invoice> updateStatus(int invoiceId, InvoiceStatus newStatus) async {
    if (newStatus == InvoiceStatus.draft) {
      throw InvoiceLockedException(
        'Eine Rechnung kann nicht wieder in den Entwurfsstatus zurückgesetzt werden.',
      );
    }

    final db = await _appDatabase.database;
    return db.transaction((txn) async {
      final existing = await _loadInvoice(txn, invoiceId);
      if (existing == null) {
        throw StateError('Rechnung #$invoiceId wurde nicht gefunden.');
      }
      if (!existing.isLocked) {
        throw StateError(
          'Entwurf muss zuerst über finalizeInvoice() finalisiert werden.',
        );
      }
      if (existing.isCreditNote && newStatus == InvoiceStatus.cancelled) {
        throw InvoiceLockedException(
          'Eine Gutschrift kann nicht storniert werden.',
        );
      }

      final updated = existing.copyWith(
        status: newStatus,
        updatedAt: DateTime.now(),
      );
      await txn.update(
        'invoices',
        {
          'status': newStatus.dbValue,
          'updated_at': updated.updatedAt.toIso8601String(),
        },
        where: 'id = ?',
        whereArgs: [invoiceId],
      );
      return updated;
    });
  }

  /// Saves the file path of the generated PDF for this invoice.
  Future<void> setPdfPath(int invoiceId, String pdfPath) async {
    final db = await _appDatabase.database;
    await db.update(
      'invoices',
      {
        'pdf_path': pdfPath,
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [invoiceId],
    );
  }

  /// Deletes drafts only. Finalized invoices must be cancelled instead.
  Future<void> deleteDraft(int invoiceId) async {
    final db = await _appDatabase.database;
    await db.transaction((txn) async {
      final existing = await _loadInvoice(txn, invoiceId);
      if (existing == null) return;
      if (existing.isLocked) {
        throw InvoiceLockedException(
          'Finalisierte Rechnungen können nicht gelöscht werden (bitte stornieren).',
        );
      }
      await txn.delete('invoices', where: 'id = ?', whereArgs: [invoiceId]);
    });
  }

  /// Permanently deletes a draft, finalized invoice, or credit note (including
  /// clearing foreign-key links from referencing credit notes and optionally
  /// removing its local PDF file).
  Future<void> deleteInvoice(
    int invoiceId, {
    bool deleteLocalPdf = true,
  }) async {
    final db = await _appDatabase.database;
    String? pdfPath;
    await db.transaction((txn) async {
      final existing = await _loadInvoice(txn, invoiceId);
      if (existing == null) return;
      pdfPath = existing.pdfPath;
      await txn.update(
        'invoices',
        {'reference_invoice_id': null},
        where: 'reference_invoice_id = ?',
        whereArgs: [invoiceId],
      );
      await txn.delete('invoices', where: 'id = ?', whereArgs: [invoiceId]);
    });

    if (!kIsWeb &&
        deleteLocalPdf &&
        pdfPath != null &&
        pdfPath!.trim().isNotEmpty) {
      try {
        final pdfFile = File(pdfPath!);
        if (await pdfFile.exists()) {
          await pdfFile.delete();
        }
      } on FileSystemException {
        // Ignore filesystem errors so DB deletion remains consistent.
      }
    }
  }

  Future<Invoice?> _loadInvoice(DatabaseExecutor executor, int id) async {
    final rows = await executor.query(
      'invoices',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final items = await _loadItems(executor, id);
    return Invoice.fromMap(rows.first, items: items);
  }

  Future<List<InvoiceItem>> _loadItems(
    DatabaseExecutor executor,
    int invoiceId,
  ) async {
    final rows = await executor.query(
      'invoice_items',
      where: 'invoice_id = ?',
      whereArgs: [invoiceId],
      orderBy: 'position ASC, id ASC',
    );
    return rows.map(InvoiceItem.fromMap).toList();
  }

  Future<List<InvoiceItem>> _replaceItems(
    DatabaseExecutor executor,
    int invoiceId,
    List<InvoiceItem> items,
  ) async {
    await executor.delete(
      'invoice_items',
      where: 'invoice_id = ?',
      whereArgs: [invoiceId],
    );

    final saved = <InvoiceItem>[];
    for (var i = 0; i < items.length; i++) {
      final normalized = items[i].copyWith(
        invoiceId: invoiceId,
        position: i + 1,
      );
      final map = normalized.toMap()..remove('id');
      final itemId = await executor.insert('invoice_items', map);
      saved.add(normalized.copyWith(id: itemId));
    }
    return saved;
  }
}
