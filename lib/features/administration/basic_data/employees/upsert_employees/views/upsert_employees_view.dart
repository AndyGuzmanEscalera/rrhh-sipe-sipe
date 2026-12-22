import 'package:rrhh_repository/rrhh_repository.dart' as repo;
import 'package:rrhh_sipe_sipe/core/auth/permissions.dart';
import 'package:rrhh_sipe_sipe/features/app/cubit/app_session_cubit.dart';
import 'package:rrhh_sipe_sipe/core/helpers/full_widget_generics.dart';
import 'package:rrhh_sipe_sipe/core/helpers/listener/listener_generic.dart';
import 'package:rrhh_sipe_sipe/features/administration/common/admin_upsert_bloc_listener.dart';
import 'package:rrhh_sipe_sipe/core/util/enums.dart';
import 'package:rrhh_sipe_sipe/core/util/form/models/form_option.dart';
import 'package:rrhh_sipe_sipe/core/util/form/validator_field/valid.dart';
import 'package:rrhh_sipe_sipe/features/administration/basic_data/employees/list_employees/cubit/employees_cubit.dart';
import 'package:rrhh_sipe_sipe/core/theme/ui_colors.dart';
import 'package:rrhh_sipe_sipe/features/administration/basic_data/employees/upsert_employees/cubit/upsert_employees_cubit.dart';
import 'package:rrhh_sipe_sipe/features/administration/basic_data/employees/upsert_employees/helpers/employee_shift_labels.dart';
import 'package:rrhh_sipe_sipe/features/administration/basic_data/employees/upsert_employees/helpers/employee_shift_vigence_ui.dart';
import 'package:rrhh_sipe_sipe/features/administration/basic_data/employees/upsert_employees/helpers/upsert_employees_inherited.dart';
import 'package:rrhh_sipe_sipe/injection/injection_bloc.dart';
import 'package:rrhh_sipe_sipe/shared/widgets/app_form_dialog.dart';
import 'package:rrhh_sipe_sipe/shared/widgets/form/app_dropdown.dart';
import 'package:rrhh_sipe_sipe/shared/widgets/form/app_text_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class UpsertEmployeesPage extends StatelessWidget {
  const UpsertEmployeesPage({
    super.key,
    required this.typeOperation,
    this.hostDialogContext,
    this.ownerContext,
  });

  final TypeOperation typeOperation;
  final BuildContext? hostDialogContext;
  final BuildContext? ownerContext;

  @override
  Widget build(BuildContext context) {
    return UpsertEmployeesInherited(
      typeOperation: typeOperation,
      child: BlocProvider(
        create: (context) => getIt<UpsertEmployeesCubit>(),
        child: UpsertEmployeesView(
          hostDialogContext: hostDialogContext,
          ownerContext: ownerContext,
        ),
      ),
    );
  }
}

class UpsertEmployeesView extends StatelessWidget {
  const UpsertEmployeesView({
    super.key,
    this.hostDialogContext,
    this.ownerContext,
  });

  final BuildContext? hostDialogContext;
  final BuildContext? ownerContext;

  @override
  Widget build(BuildContext context) {
    final inherited = UpsertEmployeesInherited.of(context);
    final listCubit = context.read<EmployeesCubit>();
    final upsertCubit = context.read<UpsertEmployeesCubit>();
    final selected = listCubit.state.selected;

    return AdminUpsertBlocListener<UpsertEmployeesCubit, UpsertEmployeesState>(
      hostDialogContext: hostDialogContext,
      ownerContext: ownerContext,
      child: MultiBlocListener(
        listeners: [
          ListenerPro<UpsertEmployeesCubit, UpsertEmployeesState>().event(
            onSuccess: (_) => listCubit.get(),
            onError: (_) => listCubit.get(),
          ),
          BlocListener<UpsertEmployeesCubit, UpsertEmployeesState>(
            listenWhen: (previous, current) =>
                previous.shiftSelection != current.shiftSelection ||
                (!previous.catalogLoaded && current.catalogLoaded),
            listener: (context, state) {
              final inheritedWidget = UpsertEmployeesInherited.of(context);
              final options = employeeShiftDropdownOptions(
                catalog: state.shifts,
                currentShiftId: state.shiftSelection == employeeShiftNoneValue
                    ? null
                    : state.shiftSelection,
              );
              _syncShiftDropdown(
                  inheritedWidget, state.shiftSelection, options);
            },
          ),
        ],
        child: FullWidgetGeneric(
          onInit: () {
            if (inherited.typeOperation == TypeOperation.create) {
              inherited.clear();
              upsertCubit.init();
              return;
            }

            if (selected != null) {
              inherited.setData(selected);
              upsertCubit.init(editing: selected);
            }
          },
          onDispose: inherited.dispose,
          child: const UpsertEmployeesBody(),
        ),
      ),
    );
  }
}

void _syncShiftDropdown(
  UpsertEmployeesInherited inherited,
  String selection,
  List<repo.WorkShift> shiftOptions,
) {
  if (selection == employeeShiftNoneValue) {
    inherited.shift.setDefaultValue(
      const FormOption(
        id: -1,
        text: 'Sin turno asignado',
        value: employeeShiftNoneValue,
      ),
    );
    return;
  }
  for (final shift in shiftOptions) {
    if (shift.id == selection) {
      inherited.shift.setDefaultValue(
        FormOption(
          id: shift.id.hashCode,
          text: shift.name,
          value: shift.id,
        ),
      );
      return;
    }
  }
}

class UpsertEmployeesBody extends StatelessWidget {
  const UpsertEmployeesBody({super.key});

  @override
  Widget build(BuildContext context) {
    final inherited = UpsertEmployeesInherited.of(context);
    final isCreate = inherited.typeOperation == TypeOperation.create;
    final upsertCubit = context.read<UpsertEmployeesCubit>();
    final listCubit = context.read<EmployeesCubit>();
    final selected = listCubit.state.selected;

    return BlocBuilder<UpsertEmployeesCubit, UpsertEmployeesState>(
      builder: (context, state) {
        if (!state.catalogLoaded) {
          return AppFormDialog(
            title: isCreate ? 'Nuevo funcionario' : 'Editar funcionario',
            maxWidth: 540,
            isLoading: true,
            isSubmitDisabled: true,
            child: const SizedBox(
              height: 120,
              child: Center(
                child: SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                ),
              ),
            ),
          );
        }

        if (!state.catalogReady) {
          return AppFormDialog(
            title: isCreate ? 'Nuevo funcionario' : 'Editar funcionario',
            maxWidth: 540,
            onSubmit: null,
            child: const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Text(
                'No se pudieron cargar unidades y cargos activos.',
              ),
            ),
          );
        }

        final unitItems = state.units
            .map(
              (unit) => FormOption<String>(
                id: unit.id.hashCode,
                text: unit.name,
                value: unit.id,
              ),
            )
            .toList();
        final positionItems = state.positions
            .map(
              (position) => FormOption<String>(
                id: position.id.hashCode,
                text: position.name,
                value: position.id,
              ),
            )
            .toList();

        final session = context.watch<AppSessionCubit?>()?.state.userSession;
        final canManageShifts =
            hasPermission(session, Permissions.attendanceManage);
        final canAssignShift = canManageShifts && state.shiftCatalogAvailable;
        final shiftEffectiveHint = employeeShiftEffectiveFromHint(
          shiftSelection: state.shiftSelection,
          initialShiftSelection: state.initialShiftSelection,
          effectiveFrom: state.shiftEffectiveFrom,
        );
        final shiftOptions = employeeShiftDropdownOptions(
          catalog: state.shifts,
          currentShiftId: state.shiftSelection == employeeShiftNoneValue
              ? null
              : state.shiftSelection,
        );
        final isLoading = state.generalStatus == GeneralStatus.loading;

        return AppFormDialog(
          title: isCreate ? 'Nuevo funcionario' : 'Editar funcionario',
          subtitle: isCreate
              ? 'Complete los datos personales y de asignación'
              : 'Actualice los datos del funcionario',
          maxWidth: 540,
          isLoading: isLoading,
          submitLabel: isCreate ? 'Registrar' : 'Guardar',
          onSubmit: () async {
            final validResult = inherited.valid();
            if (!validResult.isPassed) return;

            final unitId = inherited.unit.get();
            final positionId = inherited.position.get();
            if (unitId == null || positionId == null) return;

            final shiftValue = inherited.shift.get() ?? employeeShiftNoneValue;
            if (upsertCubit.state.shiftSelection != shiftValue) {
              upsertCubit.selectShift(shiftValue);
            }
            var acknowledgeHistorical = false;
            final effective = upsertCubit.state.shiftEffectiveFrom;
            if (upsertCubit.state.shiftAssignmentChanged &&
                effective != null &&
                employeeShiftIsHistoricalDate(effective)) {
              acknowledgeHistorical = await confirmEmployeeShiftHistoricalVigence(
                context,
                effectiveFrom: effective,
                assigning: shiftValue != employeeShiftNoneValue,
              );
              if (!acknowledgeHistorical) return;
            }

            if (isCreate) {
              await upsertCubit.save(
                firstName: inherited.firstName.getValue(),
                lastName: inherited.lastName.getValue(),
                documentNumber: inherited.document.getValue(),
                unitId: unitId,
                positionId: positionId,
                email: inherited.email.getValue(),
                phone: inherited.phone.getValue(),
                contractType: inherited.contractType.get(),
                acknowledgeHistoricalVigence: acknowledgeHistorical,
              );
            } else {
              if (selected == null) return;
              await upsertCubit.update(
                entity: selected,
                firstName: inherited.firstName.getValue(),
                lastName: inherited.lastName.getValue(),
                documentNumber: inherited.document.getValue(),
                unitId: unitId,
                positionId: positionId,
                email: inherited.email.getValue(),
                phone: inherited.phone.getValue(),
                contractType: inherited.contractType.get(),
                acknowledgeHistoricalVigence: acknowledgeHistorical,
              );
            }
          },
          child: Form(
            key: inherited.formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppTextField(
                  controller: inherited.firstName,
                  label: 'Nombres',
                  validators: [
                    RequiredValid(error: 'Campo requerido'),
                  ],
                ),
                AppTextField(
                  controller: inherited.lastName,
                  label: 'Apellidos',
                  validators: [
                    RequiredValid(error: 'Campo requerido'),
                  ],
                ),
                AppTextField(
                  controller: inherited.document,
                  label: 'Documento de identidad',
                  validators: [
                    RequiredValid(error: 'Campo requerido'),
                  ],
                ),
                AppTextField(
                  controller: inherited.email,
                  label: 'Correo (opcional)',
                  inputType: TextInputType.emailAddress,
                ),
                AppTextField(
                  controller: inherited.phone,
                  label: 'Teléfono (opcional)',
                  inputType: TextInputType.phone,
                ),
                AppDropdown<String>(
                  controller: inherited.contractType,
                  label: 'Tipo de contrato (opcional)',
                  items: const [
                    FormOption(id: 1, text: 'Planta', value: 'PLANTA'),
                    FormOption(id: 2, text: 'Consultor', value: 'CONSULTOR'),
                    FormOption(id: 3, text: 'Eventual', value: 'EVENTUAL'),
                  ],
                ),
                if (canAssignShift) ...[
                  AppDropdown<String>(
                    controller: inherited.shift,
                    label: 'Turno asignado (opcional)',
                    enabled: !isLoading,
                    items: [
                      const FormOption(
                        id: -1,
                        text: 'Sin turno asignado',
                        value: employeeShiftNoneValue,
                      ),
                      for (final shift in shiftOptions)
                        FormOption(
                          id: shift.id.hashCode,
                          text: shift.name,
                          value: shift.id,
                        ),
                    ],
                    onChanged: (option) => upsertCubit
                        .selectShift(option.value ?? employeeShiftNoneValue),
                  ),
                  if (state.selectedShift != null)
                    Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(top: 6, bottom: 4),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: UiColors.primarySoft,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: UiColors.primaryMuted),
                      ),
                      child: Text(
                        employeeShiftScheduleSummary(state.selectedShift!),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: UiColors.primary,
                        ),
                      ),
                    ),
                  if (state.shiftAssignmentChanged)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      title: const Text('Vigente desde', style: TextStyle(fontSize: 13)),
                      subtitle: Text(
                        state.shiftEffectiveFrom?.toIso8601String().split('T').first ??
                            DateTime.now().toIso8601String().split('T').first,
                      ),
                      trailing: const Icon(Icons.calendar_today_outlined, size: 20),
                      onTap: isLoading
                          ? null
                          : () async {
                              final initial = state.shiftEffectiveFrom ?? DateTime.now();
                              final picked = await showDatePicker(
                                context: context,
                                firstDate: DateTime(2020),
                                lastDate: DateTime(2100),
                                initialDate: initial,
                              );
                              if (picked != null) {
                                upsertCubit.setShiftEffectiveFrom(picked);
                              }
                            },
                    ),
                  if (shiftEffectiveHint != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(
                        shiftEffectiveHint,
                        style: const TextStyle(
                          fontSize: 12,
                          color: UiColors.textSecondary,
                        ),
                      ),
                    ),
                  if (state.shiftError.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        state.shiftError,
                        style: const TextStyle(
                          fontSize: 12,
                          color: UiColors.warning,
                        ),
                      ),
                    ),
                ] else if (canManageShifts && !state.shiftCatalogAvailable)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 8),
                    child: Text(
                      'No se pudieron cargar los turnos. Revise su conexión o permisos de asistencia.',
                      style: TextStyle(fontSize: 12, color: UiColors.warning),
                    ),
                  )
                else if (!canManageShifts)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 8),
                    child: Text(
                      'La asignación de turnos requiere permiso de gestión de asistencia (rrhh.manage).',
                      style: TextStyle(
                          fontSize: 12, color: UiColors.textSecondary),
                    ),
                  ),
                const SizedBox(height: 12),
                AppDropdown<String>(
                  controller: inherited.unit,
                  label: 'Unidad',
                  items: unitItems,
                  validators: [
                    RequiredValid(error: 'Seleccione una unidad'),
                  ],
                ),
                AppDropdown<String>(
                  controller: inherited.position,
                  label: 'Cargo',
                  items: positionItems,
                  validators: [
                    RequiredValid(error: 'Seleccione un cargo'),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
