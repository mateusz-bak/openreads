import 'package:hydrated_bloc/hydrated_bloc.dart';

class CompleteBookDetailsCardCubit extends HydratedCubit<bool> {
  CompleteBookDetailsCardCubit() : super(true);

  void show() => emit(true);

  void hide() => emit(false);

  @override
  bool? fromJson(Map<String, dynamic> json) {
    return json['show_complete_book_details_card'] as bool?;
  }

  @override
  Map<String, dynamic>? toJson(bool state) {
    return {
      'show_complete_book_details_card': state,
    };
  }
}
