import 'dart:async';

import 'package:flutter/material.dart';

final reloadGuard = ReloadGuard();

class ReloadGuard extends NavigatorObserver {
  final _blockers = <Object>{};
  final changes = ChangeNotifier();
  bool get blocked => _blockers.isNotEmpty;

  void protect(Object owner, bool active) {
    final previous = blocked;
    if (active) {
      _blockers.add(owner);
    } else {
      _blockers.remove(owner);
    }
    if (previous != blocked) scheduleMicrotask(changes.notifyListeners);
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      protect(route, route is PopupRoute<dynamic>);

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      protect(route, false);

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      protect(route, false);

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    if (newRoute != null) protect(newRoute, newRoute is PopupRoute<dynamic>);
    if (oldRoute != null) protect(oldRoute, false);
  }
}

class ReloadProtection extends StatefulWidget {
  const ReloadProtection(
      {required this.blocked, required this.child, super.key});

  final bool blocked;
  final Widget child;

  @override
  State<ReloadProtection> createState() => _ReloadProtectionState();
}

class _ReloadProtectionState extends State<ReloadProtection> {
  @override
  void initState() {
    super.initState();
    reloadGuard.protect(this, widget.blocked);
  }

  @override
  void didUpdateWidget(covariant ReloadProtection oldWidget) {
    super.didUpdateWidget(oldWidget);
    reloadGuard.protect(this, widget.blocked);
  }

  @override
  void dispose() {
    reloadGuard.protect(this, false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
