import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform;
import 'package:material_ui/material_ui.dart';

import 'app/app_dependencies.dart';
import 'core/android_theme.dart';
import 'core/app_strings.dart';
import 'core/ios_theme.dart';
import 'features/clients/clients_and_templates_screen.dart';
import 'features/invoices/invoices_screen.dart';
import 'features/profile/company_profile_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(FlinkRechnungApp(deps: AppDependencies.createDefault()));
}

/// Hauptanwendung für lokale PDF-Rechnungen und CSV-Serienimporte.
class FlinkRechnungApp extends StatefulWidget {
  const FlinkRechnungApp({
    super.key,
    required this.deps,
  });

  final AppDependencies deps;

  @override
  State<FlinkRechnungApp> createState() => _FlinkRechnungAppState();
}

class _FlinkRechnungAppState extends State<FlinkRechnungApp> {
  int _selectedIndex = 0;
  bool _checkingLock = true;
  bool _locked = false;

  @override
  void initState() {
    super.initState();
    _loadSettingsAndLock();
  }

  Future<void> _loadSettingsAndLock() async {
    final settings = await widget.deps.settingsRepository.getSettings();
    if (!mounted) return;
    widget.deps.languageNotifier.value = settings.appLanguage;
    if (!settings.biometricLockEnabled) {
      setState(() {
        _locked = false;
        _checkingLock = false;
      });
      return;
    }

    setState(() {
      _locked = true;
      _checkingLock = false;
    });
    await _unlock();
  }

  Future<void> _unlock() async {
    final ok = await widget.deps.appLockService.authenticate(
      reason: widget.deps.strings.lockReason,
    );
    if (!mounted) return;
    if (ok) {
      setState(() => _locked = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppLanguage>(
      valueListenable: widget.deps.languageNotifier,
      builder: (context, lang, _) {
        final s = AppStrings(lang);
        final pages = [
          InvoicesScreen(deps: widget.deps),
          ClientsAndTemplatesScreen(deps: widget.deps),
          CompanyProfileScreen(deps: widget.deps),
        ];

        final isApple = defaultTargetPlatform == TargetPlatform.iOS ||
            defaultTargetPlatform == TargetPlatform.macOS;

        return MaterialApp(
          title: s.appTitle,
          debugShowCheckedModeBanner: false,
          theme: isApple ? IosDesignTheme.light() : AndroidDesignTheme.light(),
          darkTheme:
              isApple ? IosDesignTheme.dark() : AndroidDesignTheme.dark(),
          themeMode: ThemeMode.system,
          home: _checkingLock
              ? const Scaffold(
                  body: Center(child: CircularProgressIndicator.adaptive()),
                )
              : _locked
                  ? Builder(
                      builder: (context) {
                        final primary = Theme.of(context).colorScheme.primary;
                        return Scaffold(
                          body: Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: ConstrainedBox(
                                constraints:
                                    const BoxConstraints(maxWidth: 360),
                                child: Card(
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 24,
                                      vertical: 32,
                                    ),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Container(
                                          width: 72,
                                          height: 72,
                                          decoration: BoxDecoration(
                                            color: primary.withValues(
                                              alpha: 0.12,
                                            ),
                                            borderRadius:
                                                BorderRadius.circular(22),
                                          ),
                                          child: Icon(
                                            isApple
                                                ? Icons
                                                    .admin_panel_settings_rounded
                                                : Icons.fingerprint_rounded,
                                            size: 38,
                                            color: primary,
                                          ),
                                        ),
                                        const SizedBox(height: 18),
                                        Text(
                                          s.lockTitle,
                                          textAlign: TextAlign.center,
                                          style: const TextStyle(
                                            fontSize: 20,
                                            fontWeight: FontWeight.w700,
                                            letterSpacing: -0.4,
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        Text(
                                          s.lockSubtitle,
                                          textAlign: TextAlign.center,
                                        ),
                                        const SizedBox(height: 22),
                                        SizedBox(
                                          width: double.infinity,
                                          child: FilledButton.icon(
                                            onPressed: _unlock,
                                            icon: const Icon(
                                              Icons.lock_open_rounded,
                                              size: 18,
                                            ),
                                            label: Text(s.unlockButton),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    )
                  : Scaffold(
                      extendBody: isApple,
                      body: pages[_selectedIndex],
                      bottomNavigationBar: isApple
                          ? LiquidGlassTabBar(
                              selectedIndex: _selectedIndex,
                              onSelected: (idx) =>
                                  setState(() => _selectedIndex = idx),
                              items: [
                                LiquidGlassTabItem(
                                  icon: Icons.description_outlined,
                                  selectedIcon: Icons.description_rounded,
                                  label: s.navInvoices,
                                ),
                                LiquidGlassTabItem(
                                  icon: Icons.people_outline_rounded,
                                  selectedIcon: Icons.people_rounded,
                                  label: s.navClients,
                                ),
                                LiquidGlassTabItem(
                                  icon: Icons.apartment_outlined,
                                  selectedIcon: Icons.apartment_rounded,
                                  label: s.navProfile,
                                ),
                              ],
                            )
                          : NavigationBar(
                              selectedIndex: _selectedIndex,
                              onDestinationSelected: (idx) =>
                                  setState(() => _selectedIndex = idx),
                              destinations: [
                                NavigationDestination(
                                  icon: const Icon(Icons.receipt_long_outlined),
                                  selectedIcon: const Icon(Icons.receipt_long),
                                  label: s.navInvoices,
                                ),
                                NavigationDestination(
                                  icon: const Icon(Icons.people_outline),
                                  selectedIcon: const Icon(Icons.people),
                                  label: s.navClients,
                                ),
                                NavigationDestination(
                                  icon: const Icon(Icons.business_outlined),
                                  selectedIcon: const Icon(Icons.business),
                                  label: s.navProfile,
                                ),
                              ],
                            ),
                    ),
        );
      },
    );
  }
}
