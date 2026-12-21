import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

/// Baca teks dari satu foto (huruf Latin), sepenuhnya di HP tanpa internet.
Future<String> recognizeImage(String path) async {
  final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
  try {
    final result = await recognizer.processImage(InputImage.fromFilePath(path));
    return result.text;
  } finally {
    await recognizer.close();
  }
}
