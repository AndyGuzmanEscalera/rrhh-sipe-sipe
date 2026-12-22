import 'package:rrhh_sipe_sipe/shared/widgets/searchable_list_toolbar.dart';
import 'package:rrhh_repository/rrhh_repository.dart';
import 'package:rrhh_sipe_sipe/core/auth/permissions.dart';
import 'package:rrhh_sipe_sipe/features/administration/basic_data/employees/list_employees/widgets/employee_shift_bulk_dialog.dart';
import 'package:rrhh_sipe_sipe/core/util/enums.dart';
import 'package:rrhh_sipe_sipe/features/administration/basic_data/employees/list_employees/cubit/employees_cubit.dart';
import 'package:rrhh_sipe_sipe/features/administration/common/admin_logical_delete_dialog.dart';
import 'package:rrhh_sipe_sipe/features/administration/common/admin_active_filter.dart';
import 'package:rrhh_sipe_sipe/features/administration/basic_data/employees/list_employees/tables/employees_table.dart';
import 'package:rrhh_sipe_sipe/features/administration/basic_data/employees/upsert_employees/views/upsert_employees_view.dart';
import 'package:rrhh_sipe_sipe/features/app/cubit/app_session_cubit.dart';
import 'package:rrhh_sipe_sipe/shared/widgets/data_grid/app_data_grid.dart';
import 'package:rrhh_sipe_sipe/shared/widgets/data_grid/app_data_grid_action.dart';
import 'package:rrhh_sipe_sipe/shared/widgets/section_header.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../employee_detail/employee_detail_page.dart';

class EmployeesBody extends StatelessWidget {
  const EmployeesBody({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.watch<AppSessionCubit>().state.userSession;
    final canManage = hasPermission(session, Permissions.employeesManage);
    final canAssignShifts = hasPermission(session, Permissions.attendanceManage);
    final cubit = context.read<EmployeesCubit>();

    return Padding(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          SectionHeader(
            title: 'Funcionarios',
            subtitle: 'Personal institucional vinculado al sistema',
            actions: [
              if (canAssignShifts)
                OutlinedButton.icon(
                  onPressed: () {
                    showEmployeeShiftBulkAssignDialog(
                      context: context,
                      shifts: context.read<EmployeesCubit>().state.shiftCatalog,
                      loadEmployeeIds: () async =>
                          (await cubit.employeesMatchingFilters()).map((e) => e.id).toList(),
                      runBulk: ({
                        required employeeIds,
                        required shiftId,
                        required effectiveFrom,
                        required acknowledgeHistoricalVigence,
                      }) =>
                          cubit.bulkAssignShift(
                        employeeIds: employeeIds,
                        shiftId: shiftId,
                        effectiveFrom: effectiveFrom,
                        acknowledgeHistoricalVigence: acknowledgeHistoricalVigence,
                      ),
                    ).then((_) => cubit.get());
                  },
                  icon: const Icon(Icons.schedule_outlined),
                  label: const Text('Asignar turno (filtros)'),
                ),
              if (canManage)
                ElevatedButton.icon(
                  onPressed: () {
                    showDialog<void>(
                      context: context,
                      builder: (dialogContext) {
                        return BlocProvider.value(
                          value: BlocProvider.of<EmployeesCubit>(context),
                          child: UpsertEmployeesPage(
                            typeOperation: TypeOperation.create,
                            hostDialogContext: dialogContext,
                            ownerContext: context,
                          ),
                        );
                      },
                    );
                  },
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Nuevo funcionario'),
                ),
            ],
          ),
          const SizedBox(height: 20),
          BlocBuilder<EmployeesCubit, EmployeesState>(
            builder: (context, state) => SearchableListToolbar(
              label: 'Buscar por nombre, apellido o CI',
              query: state.query,
              onChanged: cubit.filter,
              onRefresh: cubit.get,
              loading: state.generalStatus == GeneralStatus.loading,
              count: state.total,
            ),
          ),
          const SizedBox(height: 20),
          BlocBuilder<EmployeesCubit, EmployeesState>(
            builder: (context, state) {
              final shiftNames = {
                for (final shift in state.shiftCatalog) shift.id: shift.name,
              };
              final shifts = {...shiftNames.keys, ...cubit.assignedShiftIds};
              return LayoutBuilder(builder: (context, box) {
                final columns = box.maxWidth >= 820
                    ? 4
                    : box.maxWidth >= 440
                        ? 2
                        : 1;
                final width = (box.maxWidth - (columns - 1) * 10) / columns;
                return Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    SizedBox(
                        width: width,
                        child:
                            AdminActiveFilter(onChanged: cubit.filterActive)),
                    SizedBox(
                        width: width,
                        child: DropdownButtonFormField<String?>(
                          isExpanded: true,
                          value: cubit.contractTypeFilter,
                          decoration: const InputDecoration(
                              labelText: 'Tipo de contrato'),
                          items: const [
                            DropdownMenuItem(value: null, child: Text('Todos')),
                            DropdownMenuItem(
                                value: 'PLANTA', child: Text('Planta')),
                            DropdownMenuItem(
                                value: 'CONSULTOR', child: Text('Consultor')),
                            DropdownMenuItem(
                                value: 'EVENTUAL', child: Text('Eventual')),
                            DropdownMenuItem(
                                value: 'UNSPECIFIED',
                                child: Text('Sin especificar')),
                          ],
                          onChanged: cubit.filterContractType,
                        )),
                    SizedBox(
                        width: width,
                        child: DropdownButtonFormField<String>(
                          isExpanded: true,
                          value: cubit.unitFilter,
                          decoration: const InputDecoration(
                              labelText: 'Unidad organizacional'),
                          items: [
                            const DropdownMenuItem(
                                child: Text('Todas las unidades')),
                            for (final unit in cubit.units.entries)
                              DropdownMenuItem(
                                  value: unit.key,
                                  child: Text(unit.value,
                                      overflow: TextOverflow.ellipsis)),
                          ],
                          onChanged: cubit.filterUnit,
                        )),
                    SizedBox(
                        width: width,
                        child: DropdownButtonFormField<String>(
                          isExpanded: true,
                          value: cubit.shiftFilter,
                          decoration: const InputDecoration(
                              labelText: 'Turno asignado'),
                          items: [
                            const DropdownMenuItem(
                                child: Text('Todos los turnos')),
                            const DropdownMenuItem(
                                value: 'none',
                                child: Text('Sin turno asignado')),
                            for (final shift in shifts)
                              DropdownMenuItem(
                                  value: shift,
                                  child: Text(
                                      shiftNames[shift] ?? 'Turno asignado',
                                      overflow: TextOverflow.ellipsis)),
                          ],
                          onChanged: cubit.filterShift,
                        )),
                  ],
                );
              });
            },
          ),
          const SizedBox(height: 12),
          BlocBuilder<EmployeesCubit, EmployeesState>(
            builder: (context, state) {
              final isLoading = state.generalStatus == GeneralStatus.loading &&
                  state.list.isEmpty;
              return SizedBox(
                height: 600,
                child: AppDataGrid<EmployeeAdmin>(
                  items: state.list,
                  isLoading: isLoading,
                  emptyMessage: 'No se encontraron registros con ese criterio.',
                  columns: employeesTableColumns(),
                  onRowTap: (item) => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                          builder: (_) =>
                              EmployeeDetailPage(employeeId: item.id))),
                  actions: canManage
                      ? [
                          AppDataGridAction<EmployeeAdmin>(
                            icon: Icons.edit_outlined,
                            tooltip: 'Editar',
                            onPressed: (item) {
                              cubit.changeSelected(item);
                              showDialog<void>(
                                context: context,
                                builder: (dialogContext) {
                                  return BlocProvider.value(
                                    value: BlocProvider.of<EmployeesCubit>(
                                      context,
                                    ),
                                    child: UpsertEmployeesPage(
                                      typeOperation: TypeOperation.update,
                                      hostDialogContext: dialogContext,
                                      ownerContext: context,
                                    ),
                                  );
                                },
                              );
                            },
                          ),
                          AppDataGridAction<EmployeeAdmin>(
                            icon: Icons.check_circle_outline,
                            tooltip: 'Activar',
                            visibleWhen: (item) => !item.isActive,
                            onPressed: cubit.reactivate,
                          ),
                          AppDataGridAction<EmployeeAdmin>(
                            icon: Icons.delete_outline,
                            tooltip: 'Desactivar',
                            visibleWhen: (item) => item.isActive,
                            onPressed: (item) async {
                              final confirmed = await confirmAdminLogicalDelete(
                                context,
                                title: 'Desactivar funcionario',
                                message: '¿Desactivar a "${item.fullName}"? '
                                    'Dejará de estar disponible (eliminación lógica).',
                              );
                              if (confirmed && context.mounted) {
                                await cubit.deleteLogically(item);
                              }
                            },
                          ),
                        ]
                      : const [],
                  currentPage: state.page,
                  pageSize: state.pageSize,
                  totalItems: state.total,
                  totalPages: state.totalPages,
                  onPageChanged: cubit.changePage,
                  onPageSizeChanged: cubit.changePageSize,
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
