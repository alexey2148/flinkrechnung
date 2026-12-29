import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_dependencies.dart';
import '../../core/app_strings.dart';
import '../../core/ios_theme.dart';
import '../../core/money.dart';
import '../../core/widgets/salutation_field.dart';
import '../../data/models/client.dart';
import '../../data/models/service_template.dart';

enum _ClientsTabSection { clients, templates }

/// Verwaltung von Kunden und wiederverwendbaren Leistungsvorlagen.
class ClientsAndTemplatesScreen extends StatefulWidget {
  const ClientsAndTemplatesScreen({
    super.key,
    required this.deps,
  });

  final AppDependencies deps;

  @override
  State<ClientsAndTemplatesScreen> createState() =>
      _ClientsAndTemplatesScreenState();
}

class _ClientsAndTemplatesScreenState extends State<ClientsAndTemplatesScreen> {
  _ClientsTabSection _section = _ClientsTabSection.clients;
  List<Client> _clients = [];
  List<ServiceTemplate> _templates = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    setState(() => _loading = true);
    final clients = await widget.deps.clientRepository.listClients();
    final templates = await widget.deps.templateRepository.listTemplates();
    if (!mounted) return;
    setState(() {
      _clients = clients;
      _templates = templates;
      _loading = false;
    });
  }

  Future<void> _editClient({Client? existing}) async {
    final saved = await showDialog<Client>(
      context: context,
      builder: (_) => _ClientDialog(
        existing: existing,
        strings: widget.deps.strings,
      ),
    );
    if (saved == null) return;
    if (existing == null) {
      await widget.deps.clientRepository.insert(saved);
    } else {
      await widget.deps.clientRepository.update(saved);
    }
    await _reload();
  }

  Future<void> _editTemplate({ServiceTemplate? existing}) async {
    final saved = await showDialog<ServiceTemplate>(
      context: context,
      builder: (_) => _TemplateDialog(
        existing: existing,
        strings: widget.deps.strings,
      ),
    );
    if (saved == null) return;
    if (existing == null) {
      await widget.deps.templateRepository.insert(saved);
    } else {
      await widget.deps.templateRepository.update(saved);
    }
    await _reload();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.deps.strings;
    final isApple = IosDesignTheme.isApplePlatform(context);
    final fab = FloatingActionButton.extended(
      onPressed: _section == _ClientsTabSection.clients
          ? () => _editClient()
          : () => _editTemplate(),
      icon: const Icon(Icons.add),
      label: Text(
        _section == _ClientsTabSection.clients ? s.newClient : s.newTemplate,
      ),
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(s.clientsTemplatesTitle),
      ),
      floatingActionButton: isApple
          ? Padding(
              padding: EdgeInsets.only(
                bottom: IosDesignTheme.fabBottomPadding(context),
              ),
              child: fab,
            )
          : fab,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: SegmentedButton<_ClientsTabSection>(
              segments: [
                ButtonSegment(
                  value: _ClientsTabSection.clients,
                  icon: const Icon(Icons.people_outline),
                  label: Text(s.navClients),
                ),
                ButtonSegment(
                  value: _ClientsTabSection.templates,
                  icon: const Icon(Icons.bookmarks_outlined),
                  label: Text(s.templatesTab),
                ),
              ],
              selected: {_section},
              onSelectionChanged: (sel) =>
                  setState(() => _section = sel.first),
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _section == _ClientsTabSection.clients
                    ? _buildClientsList(s)
                    : _buildTemplatesList(s),
          ),
        ],
      ),
    );
  }

  Widget _buildClientsList(AppStrings s) {
    if (_clients.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(s.noClientsEmpty, textAlign: TextAlign.center),
        ),
      );
    }
    final isApple = IosDesignTheme.isApplePlatform(context);
    return ListView.builder(
      padding: EdgeInsets.fromLTRB(
        16,
        4,
        16,
        isApple ? IosDesignTheme.fabBottomPadding(context) + 84 : 88,
      ),
      itemCount: _clients.length,
      itemBuilder: (context, index) {
        final client = _clients[index];
        return Card(
          child: ListTile(
            title: Text(client.name),
            subtitle: Text(
              [
                client.salutation,
                if (client.street.isNotEmpty) client.street,
                if (client.postalCode.isNotEmpty || client.city.isNotEmpty)
                  '${client.postalCode} ${client.city}'.trim(),
              ].join(' • '),
            ),
            trailing: IconButton(
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                await widget.deps.clientRepository.delete(client.id!);
                await _reload();
              },
            ),
            onTap: () => _editClient(existing: client),
          ),
        );
      },
    );
  }

  Widget _buildTemplatesList(AppStrings s) {
    if (_templates.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            s.noTemplatesEmpty,
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    final isApple = IosDesignTheme.isApplePlatform(context);
    return ListView.builder(
      padding: EdgeInsets.fromLTRB(
        16,
        4,
        16,
        isApple ? IosDesignTheme.fabBottomPadding(context) + 84 : 88,
      ),
      itemCount: _templates.length,
      itemBuilder: (context, index) {
        final template = _templates[index];
        return Card(
          child: ListTile(
            title: Text(template.title),
            subtitle: Text(
              '${MoneyFormatter.formatEuroCents(template.unitPriceCents, language: s.lang)} / ${template.unit}',
            ),
            trailing: IconButton(
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                await widget.deps.templateRepository.delete(template.id!);
                await _reload();
              },
            ),
            onTap: () => _editTemplate(existing: template),
          ),
        );
      },
    );
  }
}

class _ClientDialog extends StatefulWidget {
  const _ClientDialog({
    this.existing,
    required this.strings,
  });

  final Client? existing;
  final AppStrings strings;

  @override
  State<_ClientDialog> createState() => _ClientDialogState();
}

class _ClientDialogState extends State<_ClientDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _salutationCtrl;
  late final TextEditingController _streetCtrl;
  late final TextEditingController _plzCtrl;
  late final TextEditingController _cityCtrl;
  late final TextEditingController _emailCtrl;

  @override
  void initState() {
    super.initState();
    final c = widget.existing;
    _nameCtrl = TextEditingController(text: c?.name ?? '');
    _salutationCtrl = TextEditingController(
      text: c?.salutation ??
          (widget.strings.isEn
              ? 'Dear Sir or Madam'
              : 'Sehr geehrte Damen und Herren'),
    );
    _streetCtrl = TextEditingController(text: c?.street ?? '');
    _plzCtrl = TextEditingController(text: c?.postalCode ?? '');
    _cityCtrl = TextEditingController(text: c?.city ?? '');
    _emailCtrl = TextEditingController(text: c?.email ?? '');
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _salutationCtrl.dispose();
    _streetCtrl.dispose();
    _plzCtrl.dispose();
    _cityCtrl.dispose();
    _emailCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    return AlertDialog(
      title: Text(
        widget.existing == null ? s.createClientTitle : s.editClientTitle,
      ),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _nameCtrl,
                decoration: InputDecoration(labelText: s.clientNameField),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? s.pleaseEnterName : null,
              ),
              const SizedBox(height: 10),
              SalutationField(
                nameController: _nameCtrl,
                salutationController: _salutationCtrl,
                language: s.lang,
                uiLanguage: s.lang,
                useOutlineBorder: false,
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _streetCtrl,
                decoration: InputDecoration(labelText: s.streetShort),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: TextFormField(
                      controller: _plzCtrl,
                      decoration: InputDecoration(labelText: s.postalShort),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 3,
                    child: TextFormField(
                      controller: _cityCtrl,
                      decoration: InputDecoration(labelText: s.cityShort),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _emailCtrl,
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(labelText: s.emailLabel),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(s.cancel),
        ),
        FilledButton(
          onPressed: () {
            if (!_formKey.currentState!.validate()) return;
            final now = DateTime.now();
            final base = widget.existing ??
                Client(name: '', createdAt: now, updatedAt: now);
            Navigator.of(context).pop(
              base.copyWith(
                name: _nameCtrl.text.trim(),
                salutation: _salutationCtrl.text.trim(),
                street: _streetCtrl.text.trim(),
                postalCode: _plzCtrl.text.trim(),
                city: _cityCtrl.text.trim(),
                email: _emailCtrl.text.trim(),
              ),
            );
          },
          child: Text(s.save),
        ),
      ],
    );
  }
}

class _TemplateDialog extends StatefulWidget {
  const _TemplateDialog({
    this.existing,
    required this.strings,
  });

  final ServiceTemplate? existing;
  final AppStrings strings;

  @override
  State<_TemplateDialog> createState() => _TemplateDialogState();
}

class _TemplateDialogState extends State<_TemplateDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleCtrl;
  late final TextEditingController _descCtrl;
  late final TextEditingController _unitCtrl;
  late final TextEditingController _priceCtrl;

  @override
  void initState() {
    super.initState();
    final t = widget.existing;
    _titleCtrl = TextEditingController(text: t?.title ?? '');
    _descCtrl = TextEditingController(text: t?.description ?? '');
    _unitCtrl = TextEditingController(
      text: t?.unit ?? (widget.strings.isEn ? 'Hours' : 'Stunden'),
    );
    _priceCtrl = TextEditingController(
      text: t != null
          ? (t.unitPriceCents / 100.0).toStringAsFixed(2).replaceAll('.', ',')
          : '50,00',
    );
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _unitCtrl.dispose();
    _priceCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    return AlertDialog(
      title: Text(
        widget.existing == null ? s.createTemplateTitle : s.editTemplateTitle,
      ),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _titleCtrl,
                decoration: InputDecoration(
                  labelText: s.serviceTitleField,
                  hintText: s.tr(
                    'z. B. Musterleistung / Beratung',
                    'e.g. Consulting / Sample service',
                  ),
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? s.itemTitleRequired : null,
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _descCtrl,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: s.defaultDescField,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _unitCtrl,
                      decoration: InputDecoration(labelText: s.itemUnitField),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextFormField(
                      controller: _priceCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                      ],
                      textInputAction: TextInputAction.done,
                      decoration: InputDecoration(labelText: s.priceEuroField),
                      validator: (v) {
                        final n =
                            double.tryParse((v ?? '').trim().replaceAll(',', '.'));
                        return (n == null || n < 0) ? s.invalidValue : null;
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(s.cancel),
        ),
        FilledButton(
          onPressed: () {
            if (!_formKey.currentState!.validate()) return;
            final price = double.parse(_priceCtrl.text.trim().replaceAll(',', '.'));
            Navigator.of(context).pop(
              ServiceTemplate(
                id: widget.existing?.id,
                title: _titleCtrl.text.trim(),
                description: _descCtrl.text.trim(),
                unit: _unitCtrl.text.trim().isEmpty
                    ? (s.isEn ? 'pcs' : 'Std.')
                    : _unitCtrl.text.trim(),
                unitPriceCents: MoneyFormatter.roundHalfUp(price * 100),
              ),
            );
          },
          child: Text(s.save),
        ),
      ],
    );
  }
}
