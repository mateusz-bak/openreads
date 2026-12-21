import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:openreads/core/helpers/helpers.dart';
import 'package:openreads/core/themes/app_theme.dart';
import 'package:openreads/logic/cubit/current_book_cubit.dart';
import 'package:openreads/model/book.dart';
import 'package:openreads/ui/book_screen/book_screen.dart';

class ReadStats extends StatelessWidget {
  const ReadStats({
    super.key,
    required this.title,
    required this.value,
    this.secondValue,
    this.iconData,
    this.book,
    this.onPressed,
  });

  final String title;
  final String value;
  final String? secondValue;
  final IconData? iconData;
  final Book? book;
  final Function()? onPressed;

  onTap(BuildContext context, int heroKey) {
    context.read<CurrentBookCubit>().setBook(book!);

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => BookScreen(heroTag: '${book?.id}-$heroKey'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final heroKey = Random().nextInt(1000000);

    return InkWell(
      borderRadius: BorderRadius.circular(cornerRadius),
      onTap: book != null && book!.id != null
          ? () => onTap(context, heroKey)
          : onPressed,
      child: Card.filled(
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 5),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  book != null && book!.getCoverFile() != null
                      ? Padding(
                          padding: const EdgeInsets.only(right: 10),
                          child: Hero(
                            tag: '${book?.id}-$heroKey',
                            transitionOnUserGestures: true,
                            flightShuttleBuilder: buildCoverHeroFlight,
                            child: Image.file(
                              book!.getCoverFile()!,
                              fit: BoxFit.cover,
                              width: 70,
                            ),
                          ),
                        )
                      : const SizedBox(),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        (iconData == null)
                            ? Text(
                                value,
                                style: const TextStyle(fontSize: 14),
                              )
                            : Row(
                                children: [
                                  Text(
                                    value,
                                    style: const TextStyle(fontSize: 14),
                                  ),
                                  const SizedBox(width: 5),
                                  Icon(
                                    iconData,
                                    size: 18,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .primaryContainer,
                                  ),
                                ],
                              ),
                        (secondValue == null)
                            ? const SizedBox()
                            : Text(
                                secondValue!,
                                style: const TextStyle(fontSize: 14),
                              ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
