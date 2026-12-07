import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:rrhh_api/rrhh_api.dart';
import 'package:rrhh_sipe_sipe/injection/get_it.dart';

class EmployeePhotoAvatar extends StatelessWidget {
  const EmployeePhotoAvatar(
      {required this.employeeId,
      required this.name,
      this.radius = 18,
      super.key});
  final String employeeId;
  final String name;
  final double radius;

  static final ValueNotifier<int> cacheGeneration = ValueNotifier<int>(0);

  static void bumpCacheGeneration() => cacheGeneration.value++;

  String get _initials {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((value) => value.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    return (parts.length == 1
            ? parts.first[0]
            : '${parts.first[0]}${parts.last[0]}')
        .toUpperCase();
  }

  Future<Uint8List?> _load(int generation) async {
    try {
      final response = await sl<ApiMethod>(instanceName: 'mainApi').dio.get<List<int>>(
            '/rrhh/attendance/employees/${Uri.encodeComponent(employeeId)}/photo',
            queryParameters: {'v': generation},
            options: Options(responseType: ResponseType.bytes),
          );
      final data = response.data;
      return data == null || data.isEmpty ? null : Uint8List.fromList(data);
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
      valueListenable: cacheGeneration,
      builder: (context, generation, _) => FutureBuilder<Uint8List?>(
            key: ValueKey('$employeeId-$generation'),
            future: _load(generation),
            builder: (context, snapshot) => CircleAvatar(
                  radius: radius,
                  backgroundColor:
                      Theme.of(context).colorScheme.primaryContainer,
                  foregroundColor:
                      Theme.of(context).colorScheme.onPrimaryContainer,
                  backgroundImage: snapshot.data == null
                      ? null
                      : MemoryImage(snapshot.data!),
                  child: snapshot.data == null
                      ? Text(_initials,
                          style: TextStyle(
                              fontSize: radius * .66,
                              fontWeight: FontWeight.w700))
                      : null,
                ),
          ));
}