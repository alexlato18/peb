import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'beer_style.dart';

/// Pregunta de dónde obtener la foto; cerrar el panel no cambia la selección.
/// No necesita paquetes nuevos: reutiliza image_picker del módulo de cervezas.
Future<ImageSource?> showBeerPhotoSourceSheet(BuildContext context) {
  return showModalBottomSheet<ImageSource>(
    context: context,
    backgroundColor: BeerPalette.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (sheetContext) => SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(10, 4, 10, 12),
              child: Text(
                'Añadir fotografía',
                style: TextStyle(
                  color: BeerPalette.cream,
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            ListTile(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              leading: const Icon(
                Icons.photo_camera_outlined,
                color: BeerPalette.gold,
              ),
              title: const Text('Cámara', style: TextStyle(
                  color: BeerPalette.cream,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),),
              subtitle: const Text('Hacer una foto ahora'),
              onTap: () => Navigator.pop(sheetContext, ImageSource.camera),
            ),
            const SizedBox(height: 4),
            ListTile(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              leading: const Icon(
                Icons.photo_library_outlined,
                color: BeerPalette.gold,
              ),
              title: const Text('Galería', style: TextStyle(
                  color: BeerPalette.cream,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),),
              subtitle: const Text('Elegir una foto que ya tienes'),
              onTap: () => Navigator.pop(sheetContext, ImageSource.gallery),
            ),
          ],
        ),
      ),
    ),
  );
}
