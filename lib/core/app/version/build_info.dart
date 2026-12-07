import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// Crédito del desarrollador mostrado en login y barra lateral (web).
const kDeveloperCredit = 'Desarrollado por Valle Bytes Solutions';

class BuildInfo {
  static const version =
      String.fromEnvironment('RRHH_VERSION', defaultValue: '1.0.0');
  static const commit = String.fromEnvironment('RRHH_COMMIT');
  static const date = String.fromEnvironment('RRHH_BUILD_DATE');
  static const id = String.fromEnvironment('RRHH_BUILD_ID');
}

class BuildCredit extends StatelessWidget {
  const BuildCredit({this.color, this.alignment = TextAlign.start, super.key});

  final Color? color;
  final TextAlign alignment;

  @override
  Widget build(BuildContext context) {
    if (!kIsWeb) return const SizedBox.shrink();
    final local = DateTime.tryParse(BuildInfo.date)
        ?.toUtc()
        .subtract(const Duration(hours: 4));
    final lines = [
      'Versión ${BuildInfo.version}'
          '${BuildInfo.commit.isEmpty ? '' : ' · ${BuildInfo.commit}'}',
      if (local != null)
        '${DateFormat('dd/MM/yyyy HH:mm').format(local)} · La Paz',
      kDeveloperCredit,
    ];
    return Text(lines.join('\n'),
        textAlign: alignment,
        style: Theme.of(context)
            .textTheme
            .labelSmall
            ?.copyWith(color: color, height: 1.45));
  }
}
