import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'database.dart';
import 'library_repository.dart';

/// Wird in `main.dart` mit der geöffneten Datenbank überschrieben.
final databaseProvider = Provider<AppDatabase>(
  (ref) =>
      throw UnimplementedError('databaseProvider muss überschrieben werden'),
);

final repositoryProvider = Provider<LibraryRepository>(
  (ref) => LibraryRepository(ref.watch(databaseProvider)),
);

final libraryProvider = StreamProvider<LibrarySnapshot>(
  (ref) => ref.watch(repositoryProvider).watchLibrary(),
);
