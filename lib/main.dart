import 'dart:async';
import 'dart:developer' as developer;

import 'package:flutter/foundation.dart'
    show PlatformDispatcher, TargetPlatform, defaultTargetPlatform, kReleaseMode;
import 'package:material_ui/material_ui.dart';

import 'app/app_dependencies.dart';
import 'core/android_theme.dart';
import 'core/app_strings.dart';
import 'core/ios_theme.dart';
import 'data/database/database_factory_init.dart';
import 'features/clients/clients_and_templates_screen.dart';
import 'features/invoices/invoices_screen.dart';
import 'features/profile/company_profile_screen.dart';
import 'services/app_lock_service.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  initDatabaseFactory();
  FlutterError.onError = (FlutterErrorDetails details) {
    developer.log(
      'FlutterError',
      name: 'FlinkRechnung',
      error: details.exception,
      stackTrace: details.stack,
    );
    if (!kReleaseMode) {
      FlutterError.presentError(details);
    }
  };
  PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
    developer.log(
      'Uncaught async error',
      name: 'FlinkRechnung',
      error: error,
      stackTrace: stack,
    );
    return true;
  };
  if (kReleaseMode) {
    ErrorWidget.builder = (_) => const Material(
          child: Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.error_outline_rounded, size: 40),
                  SizedBox(height: 12),
                  Text(
                    'Ein unerwarteter Fehler ist aufgetreten.\nBitte die App neu starten.',
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        );
  }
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

class _FlinkRechnungAppState extends State<FlinkRechnungApp>
    with WidgetsBindingObserver {
  int _selectedIndex = 0;
  bool _checkingLock = true;
  bool _locked = false;
  bool _unlockedOnce = false;
  bool _privacyShieldVisible = false;
  bool _authenticating = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.deps.biometricLockNotifier
        .addListener(_onBiometricLockSettingChanged);
    _loadSettingsAndLock();
  }

  @override
  void didUpdateWidget(covariant FlinkRechnungApp oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.deps != widget.deps) {
      oldWidget.deps.biometricLockNotifier
          .removeListener(_onBiometricLockSettingChanged);
      widget.deps.biometricLockNotifier
          .addListener(_onBiometricLockSettingChanged);
      unawaited(
        AppSecurityPlatformChannel.setSecureScreen(
          widget.deps.biometricLockNotifier.value,
        ),
      );
    }
  }

  @override
  void dispose() {
    widget.deps.biometricLockNotifier
        .removeListener(_onBiometricLockSettingChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _onBiometricLockSettingChanged() {
    final enabled = widget.deps.biometricLockNotifier.value;
    unawaited(AppSecurityPlatformChannel.setSecureScreen(enabled));
    if (!enabled && mounted && _privacyShieldVisible) {
      setState(() => _privacyShieldVisible = false);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final lockEnabled = widget.deps.biometricLockNotifier.value;
    if (!lockEnabled || _checkingLock) {
      if (_privacyShieldVisible && mounted) {
        setState(() => _privacyShieldVisible = false);
      }
      return;
    }

    // Ignore lifecycle churn caused by the OS biometric prompt itself.
    if (_authenticating) return;

    switch (state) {
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
        if (!_privacyShieldVisible && mounted) {
          setState(() => _privacyShieldVisible = true);
        }
        break;
      case AppLifecycleState.paused:
        if ((!_locked || !_privacyShieldVisible) && mounted) {
          setState(() {
            _locked = true;
            _privacyShieldVisible = true;
          });
        }
        break;
      case AppLifecycleState.resumed:
        if (_privacyShieldVisible && mounted) {
          setState(() => _privacyShieldVisible = false);
        }
        if (_locked) {
          unawaited(_unlock());
        }
        break;
      case AppLifecycleState.detached:
        break;
    }
  }

  Future<void> _loadSettingsAndLock() async {
    final settings = await widget.deps.settingsRepository.getSettings();
    if (!mounted) return;
    widget.deps.languageNotifier.value = settings.appLanguage;
    widget.deps.biometricLockNotifier.value = settings.biometricLockEnabled;
    unawaited(
      AppSecurityPlatformChannel.setSecureScreen(settings.biometricLockEnabled),
    );
    if (!settings.biometricLockEnabled) {
      setState(() {
        _locked = false;
        _unlockedOnce = true;
        _privacyShieldVisible = false;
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
    if (_authenticating) return;
    _authenticating = true;
    try {
      final ok = await widget.deps.appLockService.authenticate(
        reason: widget.deps.strings.lockReason,
      );
      if (!mounted) return;
      if (ok) {
        setState(() {
          _locked = false;
          _unlockedOnce = true;
          _privacyShieldVisible = false;
        });
      }
    } finally {
      _authenticating = false;
    }
  }

  Widget _buildLockScreen(BuildContext context, AppStrings s, bool isApple) {
    final primary = Theme.of(context).colorScheme.primary;
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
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
                        color: primary.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(22),
                      ),
                      child: Icon(
                        isApple
                            ? Icons.admin_panel_settings_rounded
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
  }

  Widget _buildPrivacyShield(BuildContext context, AppStrings s, bool isApple) {
    final primary = Theme.of(context).colorScheme.primary;
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                color: primary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(22),
              ),
              child: Icon(
                isApple
                    ? Icons.admin_panel_settings_rounded
                    : Icons.lock_rounded,
                size: 40,
                color: primary,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              s.appTitle,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
          ],
        ),
      ),
    );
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
          builder: (context, child) {
            final content = child ?? const SizedBox.shrink();
            final obscured = _unlockedOnce && (_locked || _privacyShieldVisible);
            return Stack(
              children: [
                Offstage(offstage: obscured, child: content),
                if (obscured)
                  Positioned.fill(
                    child: _locked
                        ? _buildLockScreen(context, s, isApple)
                        : _buildPrivacyShield(context, s, isApple),
                  ),
              ],
            );
          },
          home: _checkingLock
              ? const Scaffold(
                  body: Center(child: CircularProgressIndicator.adaptive()),
                )
              : (!_unlockedOnce && _locked)
                  ? Builder(
                      builder: (context) =>
                          _buildLockScreen(context, s, isApple),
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
