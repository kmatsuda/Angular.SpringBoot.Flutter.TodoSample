import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';

/// 選んだ・撮った画像
class PickedPhoto {
  const PickedPhoto(this.bytes, this.filename);

  final Uint8List bytes;
  final String filename;
}

/// 写真アルバムからの選択とカメラでの撮影。テストでは偽物に差し替える。
abstract class PhotoPicker {
  /// アルバムから最大 [limit] 枚選ぶ。選ばなければ空
  Future<List<PickedPhoto>> pickFromAlbum(int limit);

  /// カメラで 1 枚撮る。撮らずに閉じたら null
  Future<PickedPhoto?> takePhoto();
}

/// image_picker による実装。
/// 送信量を抑えるため長辺 1600px・JPEG 品質 85 に縮小する（iOS では HEIC も JPEG になる）。
class DevicePhotoPicker implements PhotoPicker {
  DevicePhotoPicker();

  final _picker = ImagePicker();
  static const _maxSize = 1600.0;
  static const _quality = 85;

  @override
  Future<List<PickedPhoto>> pickFromAlbum(int limit) async {
    if (limit <= 0) return const [];
    // pickMultiImage の limit は 2 以上でなければならないため、1 枚のときは pickImage を使う
    final files = limit == 1
        ? [
            ?await _picker.pickImage(
              source: ImageSource.gallery,
              maxWidth: _maxSize,
              maxHeight: _maxSize,
              imageQuality: _quality,
              requestFullMetadata: false,
            ),
          ]
        : await _picker.pickMultiImage(
            limit: limit,
            maxWidth: _maxSize,
            maxHeight: _maxSize,
            imageQuality: _quality,
            requestFullMetadata: false,
          );
    return [for (final file in files.take(limit)) PickedPhoto(await file.readAsBytes(), file.name)];
  }

  @override
  Future<PickedPhoto?> takePhoto() async {
    final file = await _picker.pickImage(
      source: ImageSource.camera,
      maxWidth: _maxSize,
      maxHeight: _maxSize,
      imageQuality: _quality,
      requestFullMetadata: false,
    );
    return file == null ? null : PickedPhoto(await file.readAsBytes(), file.name);
  }
}
