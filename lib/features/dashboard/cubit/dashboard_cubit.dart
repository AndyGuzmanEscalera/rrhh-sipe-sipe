import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:rrhh_repository/rrhh_repository.dart';
import 'package:rrhh_sipe_sipe/core/datetime/institutional_clock.dart';

part 'dashboard_state.dart';

class DashboardCubit extends Cubit<DashboardState> {
  DashboardCubit(this._repository) : super(const DashboardState());

  final AttendanceRepository _repository;

  Future<void> initialize() => load();

  Future<void> load({bool refresh = false}) async {
    if (state.loading) return;
    final month = InstitutionalClock.currentMonth();
    final from = month.start;
    final to = month.end;
    refresh = refresh && state.rangeStart == from;

    emit(state.copyWith(
      loading: true,
      rangeStart: from,
      rangeEnd: to,
      overview: refresh ? state.overview : null,
      error: refresh ? state.error : '',
      partialError: refresh ? state.partialError : '',
    ));

    final result = await _repository.dashboardOverview(
      dateFrom: from,
      dateTo: to,
    );
    if (isClosed) return;

    result.when(
      ok: (overview) => emit(state.copyWith(
        loading: false,
        overview: overview,
        error: '',
        partialError: '',
      )),
      err: (failure) {
        final previous = state.overview;
        if (refresh && previous != null) {
          emit(state.copyWith(
            loading: false,
            partialError: failure.message,
          ));
        } else {
          emit(state.copyWith(
            loading: false,
            error: failure.message,
            overview: refresh ? previous : null,
          ));
        }
      },
    );
  }

  Future<void> refresh() => load(refresh: true);
}
