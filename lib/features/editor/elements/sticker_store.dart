import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/settings.dart';

/// Eigener Sticker aus einem Bild (verkleinert, als PNG gespeichert).
class CustomSticker {
  const CustomSticker(this.id, this.png);
  final String id;
  final Uint8List png;
}

/// Zuletzt benutzte und favorisierte Sticker sowie eigene Bild-Sticker.
/// Wird lokal gespeichert (SharedPreferences).
class StickerState {
  const StickerState({
    this.recent = const [],
    this.favorites = const [],
    this.custom = const [],
  });

  /// Sticker-IDs; eigene Sticker beginnen mit „custom:“.
  final List<String> recent;
  final List<String> favorites;
  final List<CustomSticker> custom;

  CustomSticker? customById(String id) {
    for (final c in custom) {
      if (c.id == id) return c;
    }
    return null;
  }
}

class StickerStore extends Notifier<StickerState> {
  static const _key = 'stickers';

  @override
  StickerState build() {
    final raw = ref.watch(sharedPrefsProvider).getString(_key);
    if (raw == null) return const StickerState();
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      return StickerState(
        recent: [for (final e in (j['recent'] as List? ?? const [])) '$e'],
        favorites: [for (final e in (j['fav'] as List? ?? const [])) '$e'],
        custom: [
          for (final e in (j['custom'] as List? ?? const []))
            CustomSticker('${(e as Map)['id']}', base64Decode('${e['png']}')),
        ],
      );
    } catch (_) {
      return const StickerState();
    }
  }

  void _save(StickerState s) {
    state = s;
    ref
        .read(sharedPrefsProvider)
        .setString(
          _key,
          jsonEncode({
            'recent': s.recent,
            'fav': s.favorites,
            'custom': [
              for (final c in s.custom)
                {'id': c.id, 'png': base64Encode(c.png)},
            ],
          }),
        );
  }

  void used(String id) {
    final r = [id, ...state.recent.where((e) => e != id)];
    _save(
      StickerState(
        recent: r.length > 16 ? r.sublist(0, 16) : r,
        favorites: state.favorites,
        custom: state.custom,
      ),
    );
  }

  void toggleFavorite(String id) {
    final f = [...state.favorites];
    f.contains(id) ? f.remove(id) : f.add(id);
    _save(
      StickerState(recent: state.recent, favorites: f, custom: state.custom),
    );
  }

  /// Legt aus einem Bild einen eigenen Sticker an (max. 320 px).
  Future<bool> addCustom(Uint8List bytes) async {
    try {
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      var img = frame.image;
      final longest = img.width > img.height ? img.width : img.height;
      if (longest > 320) {
        final f = 320 / longest;
        final c2 = await ui.instantiateImageCodec(
          bytes,
          targetWidth: (img.width * f).round(),
          targetHeight: (img.height * f).round(),
        );
        img.dispose();
        img = (await c2.getNextFrame()).image;
      }
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      img.dispose();
      if (data == null) return false;
      final s = CustomSticker(
        'custom:${const Uuid().v4()}',
        data.buffer.asUint8List(),
      );
      final custom = [s, ...state.custom];
      _save(
        StickerState(
          recent: state.recent,
          favorites: state.favorites,
          custom: custom.length > 40 ? custom.sublist(0, 40) : custom,
        ),
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  void removeCustom(String id) {
    _save(
      StickerState(
        recent: state.recent.where((e) => e != id).toList(),
        favorites: state.favorites.where((e) => e != id).toList(),
        custom: state.custom.where((c) => c.id != id).toList(),
      ),
    );
  }
}

final stickerStoreProvider = NotifierProvider<StickerStore, StickerState>(
  StickerStore.new,
);
