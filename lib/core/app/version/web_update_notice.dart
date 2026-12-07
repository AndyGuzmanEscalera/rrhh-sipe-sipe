import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:rrhh_sipe_sipe/core/theme/ui_colors.dart';

import 'build_info.dart';
import 'reload_guard.dart';
import 'version_platform.dart';

class WebUpdateNotice extends StatelessWidget {
  const WebUpdateNotice({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      kIsWeb && BuildInfo.id.isNotEmpty ? _UpdateMonitor(child: child) : child;
}

class _UpdateMonitor extends StatefulWidget {
  const _UpdateMonitor({required this.child});
  final Widget child;

  @override
  State<_UpdateMonitor> createState() => _UpdateMonitorState();
}

class _UpdateMonitorState extends State<_UpdateMonitor> {
  static const _interval = Duration(minutes: 5);
  final _focus = <StreamSubscription<void>>[];
  late final Timer _timer;
  DateTime? _lastCheck;
  DateTime? _deferredUntil;
  (String, String)? _published;
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    for (final stream in versionFocusEvents) {
      _focus.add(stream.listen((_) => _check()));
    }
    _timer = Timer.periodic(_interval, (_) => _check());
    _check();
  }

  Future<void> _check() async {
    final now = DateTime.now();
    final previous = _lastCheck;
    if (_checking ||
        (previous != null &&
            now.difference(previous) < const Duration(seconds: 1))) return;
    _checking = true;
    _lastCheck = now;
    try {
      final body = await readPublishedVersion();
      if (body == null || !mounted) return;
      final data = jsonDecode(body);
      if (data is! Map<String, dynamic>) return;
      final id = data['buildId'];
      final version = data['version'];
      if (id is! String ||
          !RegExp(r'^[0-9a-f-]{36}$').hasMatch(id) ||
          version is! String ||
          version.isEmpty ||
          version.length > 64) return;
      setState(() {
        if (_published?.$1 != id) _deferredUntil = null;
        _published = id == BuildInfo.id ? null : (id, version);
      });
    } catch (_) {
      // A temporary network failure leaves this build usable.
    } finally {
      _checking = false;
    }
  }

  @override
  void dispose() {
    _timer.cancel();
    for (final subscription in _focus) {
      subscription.cancel();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: reloadGuard.changes,
        child: widget.child,
        builder: (context, child) {
          final next = _published;
          final deferred = _deferredUntil;
          final visible = next != null &&
              !reloadGuard.blocked &&
              (deferred == null || !DateTime.now().isBefore(deferred));
          return Column(children: [
            if (visible)
              SafeArea(
                  bottom: false,
                  child: MaterialBanner(
                    leading: const Icon(Icons.system_update_alt,
                        color: UiColors.primary),
                    backgroundColor: UiColors.primarySoft,
                    content: Semantics(
                      liveRegion: true,
                      child: Text(
                        'Nueva compilación de RRHH disponible (${next.$2}).',
                        style: const TextStyle(color: UiColors.textPrimary),
                      ),
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => setState(() =>
                            _deferredUntil = DateTime.now().add(_interval)),
                        child: const Text('Más tarde'),
                      ),
                      FilledButton(
                        onPressed: () {
                          if (!reloadGuard.blocked) reloadWebBuild(next.$1);
                        },
                        child: const Text('Actualizar ahora'),
                      ),
                    ],
                  )),
            Expanded(child: child!),
          ]);
        },
      );
}
