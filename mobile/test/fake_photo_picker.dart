import 'dart:convert';
import 'dart:typed_data';

import 'package:todo_app/todo/photo_picker.dart';

/// 1×1 の PNG
final Uint8List tinyPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

/// 写真アルバム・カメラの偽物。アルバムは [albumPhotos] 枚から選ぶ（上限で切る）、
/// カメラは [cameraShots] 回撮ったら閉じる
class FakePhotoPicker implements PhotoPicker {
  int albumPhotos = 0;
  int cameraShots = 0;

  /// アルバムを開いたときに渡された上限
  final List<int> albumLimits = [];
  int cameraOpened = 0;

  PickedPhoto _photo(String name) => PickedPhoto(Uint8List.fromList(tinyPng), name);

  @override
  Future<List<PickedPhoto>> pickFromAlbum(int limit) async {
    albumLimits.add(limit);
    return [for (var i = 0; i < albumPhotos && i < limit; i++) _photo('album$i.png')];
  }

  @override
  Future<PickedPhoto?> takePhoto() async {
    cameraOpened++;
    if (cameraShots <= 0) return null;
    cameraShots--;
    return _photo('camera$cameraOpened.png');
  }
}
