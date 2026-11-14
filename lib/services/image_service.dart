import 'package:flutter/services.dart';

/// 图片插入：从相册选、调系统相机拍。
/// 原生侧负责把选中的图/拍好的照片落到应用私有目录，返回绝对路径。
class ImageService {
  static const MethodChannel _channel = MethodChannel('com.example.studyapp/image');

  static Future<String?> pickFromGallery() async {
    return _channel.invokeMethod<String>('pickImage');
  }

  static Future<String?> takePhoto() async {
    return _channel.invokeMethod<String>('takePhoto');
  }
}
