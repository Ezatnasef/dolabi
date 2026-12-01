from __future__ import annotations

import io
import unittest

from PIL import Image

from app.errors import ErrorCode, WorkerError
from app.inference.output import validate_png
from app.inference.preprocessing import (
    TARGET_SIZE,
    decode_image,
    prepare_garment,
    prepare_mask,
    prepare_person,
    validate_mask,
)


def make_image(image_format: str = "PNG", size: tuple[int, int] = (32, 48)) -> bytes:
    image = Image.new("RGB", size, (120, 40, 20))
    output = io.BytesIO()
    image.save(output, format=image_format)
    return output.getvalue()


class PreprocessingTests(unittest.TestCase):
    def test_decodes_supported_image_and_checks_declared_mime(self) -> None:
        for image_format, mime in (("PNG", "image/png"), ("JPEG", "image/jpeg"), ("WEBP", "image/webp")):
            with self.subTest(image_format=image_format):
                decoded = decode_image(make_image(image_format), mime, max_bytes=1024, max_pixels=10000)
                self.assertEqual(decoded.mime_type, mime)
                self.assertEqual(decoded.image.mode, "RGB")

        with self.assertRaises(WorkerError) as raised:
            decode_image(make_image(), "image/jpeg", max_bytes=1024, max_pixels=10000)
        self.assertEqual(raised.exception.code, ErrorCode.UNSUPPORTED_IMAGE)

    def test_applies_exif_orientation_before_preprocessing(self) -> None:
        image = Image.new("RGB", (3, 2), (20, 40, 60))
        exif = image.getexif()
        exif[274] = 6
        output = io.BytesIO()
        image.save(output, format="JPEG", exif=exif)

        decoded = decode_image(
            output.getvalue(),
            "image/jpeg",
            max_bytes=1024,
            max_pixels=10000,
        )

        self.assertEqual(decoded.image.size, (2, 3))

    def test_rejects_empty_corrupt_oversized_and_too_many_pixels(self) -> None:
        cases = [
            (b"", 1024, 10000, ErrorCode.INVALID_IMAGE),
            (b"not an image", 1024, 10000, ErrorCode.UNSUPPORTED_IMAGE),
            (make_image()[:-8], 1024, 10000, ErrorCode.INVALID_IMAGE),
            (make_image(), 1, 10000, ErrorCode.IMAGE_TOO_LARGE),
            (make_image(size=(101, 100)), 10000, 10000, ErrorCode.IMAGE_TOO_LARGE),
        ]
        for data, max_bytes, max_pixels, code in cases:
            with self.subTest(code=code):
                with self.assertRaises(WorkerError) as raised:
                    decode_image(data, None, max_bytes=max_bytes, max_pixels=max_pixels)
                self.assertEqual(raised.exception.code, code)

    def test_person_and_garment_match_model_size(self) -> None:
        source = Image.new("RGB", (200, 80), (20, 40, 60))
        self.assertEqual(prepare_person(source).size, TARGET_SIZE)
        garment = prepare_garment(source)
        self.assertEqual(garment.size, TARGET_SIZE)
        self.assertEqual(garment.getpixel((0, 0)), (255, 255, 255))

    def test_preprocessing_matches_pinned_catvton_crop_and_padding(self) -> None:
        person_source = Image.new("RGB", (4, 2))
        colors = ((255, 0, 0), (0, 255, 0), (0, 0, 255), (255, 255, 0))
        for x, color in enumerate(colors):
            for y in range(2):
                person_source.putpixel((x, y), color)
        person = prepare_person(person_source)
        self.assertEqual(person.getpixel((0, 0)), colors[1])
        self.assertEqual(person.getpixel((767, 1023)), colors[1])

        garment = prepare_garment(Image.new("RGB", (2, 4), "blue"))
        self.assertEqual(garment.getpixel((0, 0)), (255, 255, 255))
        self.assertEqual(garment.getpixel((128, 0)), (0, 0, 255))
        self.assertEqual(garment.getpixel((639, 1023)), (0, 0, 255))

    def test_mask_is_resized_to_the_pinned_model_input_size(self) -> None:
        mask = Image.new("L", (4, 2), 0)
        mask.putpixel((1, 0), 255)

        prepared = prepare_mask(mask)

        self.assertEqual(prepared.size, TARGET_SIZE)
        self.assertGreater(prepared.getextrema()[1], prepared.getextrema()[0])

    def test_rejects_uniform_mask_and_invalid_png_output(self) -> None:
        with self.assertRaises(WorkerError):
            validate_mask(Image.new("L", TARGET_SIZE, 255))
        output = io.BytesIO()
        Image.new("RGB", TARGET_SIZE, (20, 40, 60)).save(output, format="PNG")
        validate_png(output.getvalue())
        with self.assertRaises(WorkerError):
            validate_png(b"invalid")


if __name__ == "__main__":
    unittest.main()
