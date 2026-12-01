import 'package:hydrated_bloc/hydrated_bloc.dart';

class DeveloperModeCubit extends HydratedCubit<bool> {
  DeveloperModeCubit() : super(false);

  void setDeveloperMode(bool enabled) => emit(enabled);

  @override
  bool? fromJson(Map<String, dynamic> json) {
    return json['developer_mode'] as bool?;
  }

  @override
  Map<String, dynamic>? toJson(bool state) {
    return {
      'developer_mode': state,
    };
  }
}
