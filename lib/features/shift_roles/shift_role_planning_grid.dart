import 'package:flutter/material.dart';
import 'package:rrhh_repository/rrhh_repository.dart';

import '../../core/l10n/rrhh_format.dart';
import 'shift_role_editor_state.dart';

typedef ShiftRoleCellBuilder = Widget Function(ShiftRoleEditorMember member, DateTime day);

class ShiftRolePlanningGrid extends StatelessWidget {
  const ShiftRolePlanningGrid({
    super.key,
    required this.members,
    required this.days,
    required this.employeesById,
    required this.readOnly,
    required this.selectedEmployees,
    required this.selectedDays,
    required this.horizontalController,
    required this.buildCell,
    required this.onToggleEmployee,
    required this.onToggleDay,
    required this.onCellTap,
  });

  final List<ShiftRoleEditorMember> members;
  final List<DateTime> days;
  final Map<String, EmployeeAdmin> employeesById;
  final bool readOnly;
  final Set<String> selectedEmployees;
  final Set<String> selectedDays;
  final ScrollController horizontalController;
  final ShiftRoleCellBuilder buildCell;
  final void Function(String employeeId, bool selected) onToggleEmployee;
  final void Function(DateTime day) onToggleDay;
  final void Function(ShiftRoleEditorMember member, DateTime day) onCellTap;

  static const _nameWidth = 220.0;
  static const _colWidth = 88.0;
  static const _headerHeight = 40.0;
  static const _rowHeight = 44.0;

  @override
  Widget build(BuildContext context) {
    final dayGridWidth = days.length * _colWidth;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: _headerHeight,
          child: Row(
            children: [
              const SizedBox(
                width: _nameWidth,
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12),
                  child: Text('Funcionario', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  controller: horizontalController,
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(
                    width: dayGridWidth,
                    child: Row(
                      children: [
                        for (final day in days)
                          SizedBox(
                            width: _colWidth,
                            child: InkWell(
                              onTap: readOnly ? null : () => onToggleDay(day),
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: RrhhFormat.esFinDeSemana(day)
                                      ? Theme.of(context)
                                          .colorScheme
                                          .surfaceContainerHighest
                                          .withOpacity(0.6)
                                      : null,
                                ),
                                child: Center(
                                  child: Text(
                                    RrhhFormat.encabezadoDia(day),
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontWeight: selectedDays.contains(
                                              day.toIso8601String().split('T').first)
                                          ? FontWeight.bold
                                          : FontWeight.w500,
                                      fontSize: 12,
                                      color: RrhhFormat.esFinDeSemana(day)
                                          ? Theme.of(context).colorScheme.onSurfaceVariant
                                          : null,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: ListView.builder(
            itemCount: members.length,
            itemBuilder: (context, index) {
              final member = members[index];
              final name = employeesById[member.employeeId]?.fullName ?? member.employeeId;
              final selected = selectedEmployees.contains(member.employeeId);
              return SizedBox(
                height: _rowHeight,
                child: Row(
                  children: [
                    SizedBox(
                      width: _nameWidth,
                      child: CheckboxListTile(
                        value: selected,
                        onChanged: readOnly
                            ? null
                            : (v) => onToggleEmployee(member.employeeId, v == true),
                        title: Text(
                          name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 13),
                        ),
                        controlAffinity: ListTileControlAffinity.leading,
                        dense: true,
                        contentPadding: const EdgeInsets.only(left: 4),
                      ),
                    ),
                    Expanded(
                      child: SingleChildScrollView(
                        controller: horizontalController,
                        scrollDirection: Axis.horizontal,
                        child: SizedBox(
                          width: dayGridWidth,
                          height: _rowHeight,
                          child: Row(
                            children: [
                              for (final day in days)
                                SizedBox(
                                  width: _colWidth,
                                  child: Center(
                                    child: InkWell(
                                      onTap: () => onCellTap(member, day),
                                      child: buildCell(member, day),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}