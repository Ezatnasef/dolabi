import 'package:image/image.dart' as image;

class ClothingColorEstimate {
  const ClothingColorEstimate({required this.name, required this.value});

  final String name;
  final int value;
}

ClothingColorEstimate estimateClothingColor(image.Image source) {
  final left = source.width ~/ 5;
  final right = source.width - left;
  final top = source.height ~/ 10;
  final bottom = source.height - top;
  var red = 0;
  var green = 0;
  var blue = 0;
  var count = 0;

  for (var y = top; y < bottom; y += 4) {
    for (var x = left; x < right; x += 4) {
      final pixel = source.getPixel(x, y);
      final r = pixel.r.toInt();
      final g = pixel.g.toInt();
      final b = pixel.b.toInt();
      final maxChannel = r > g ? (r > b ? r : b) : (g > b ? g : b);
      final minChannel = r < g ? (r < b ? r : b) : (g < b ? g : b);
      if (minChannel >= 170 && maxChannel - minChannel <= 65) {
        continue;
      }
      red += r;
      green += g;
      blue += b;
      count++;
    }
  }

  if (count == 0) {
    for (var y = top; y < bottom; y += 4) {
      for (var x = left; x < right; x += 4) {
        final pixel = source.getPixel(x, y);
        red += pixel.r.toInt();
        green += pixel.g.toInt();
        blue += pixel.b.toInt();
        count++;
      }
    }
  }

  final r = red ~/ count;
  final g = green ~/ count;
  final b = blue ~/ count;
  final isBlue = b > r * 1.12 && b > g * 1.05;
  final maxChannel = r > g ? (r > b ? r : b) : (g > b ? g : b);
  final name = r > 210 && g > 210 && b > 210
      ? 'White'
      : isBlue
      ? 'Blue'
      : maxChannel < 65
      ? 'Black'
      : g > r * 1.12 && g > b * 1.05
      ? 'Sage'
      : b > r * 1.15
      ? 'Blue'
      : r > b * 1.2
      ? 'Rose'
      : 'Camel';

  return ClothingColorEstimate(
    name: name,
    value: 0xff000000 | (r << 16) | (g << 8) | b,
  );
}
