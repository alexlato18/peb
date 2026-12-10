import 'package:flutter/material.dart';

class BeerPalette {
  static const background = Color(0xFF101316);
  static const surface = Color(0xFF1B2226);
  static const surface2 = Color(0xFF252F32);
  static const border = Color(0xFF354044);
  static const gold = Color(0xFFF0B955);
  static const cream = Color(0xFFF8EFE0);
  static const muted = Color(0xFF9CA9AC);
  static const green = Color(0xFF8FCAA0);
}

class BeerPanel extends StatelessWidget {
  const BeerPanel({super.key, required this.child, this.padding=const EdgeInsets.all(16)});
  final Widget child;
  final EdgeInsetsGeometry padding;
  @override Widget build(BuildContext context) => Container(
    width: double.infinity, padding:padding,
    decoration: BoxDecoration(color:BeerPalette.surface,
      border:Border.all(color:BeerPalette.border.withOpacity(.75)),
      borderRadius:BorderRadius.circular(20)), child:child);
}

class BeerArtwork extends StatelessWidget {
  const BeerArtwork({super.key, this.imageUrl, this.iconSize=46,
    this.height=120,this.style, this.name});
  final String? imageUrl;
  final double iconSize;
  final double height;
  final String? style;
  final String? name;

  @override Widget build(BuildContext context) => ClipRRect(
    borderRadius:BorderRadius.circular(14),
    child: Container(
      width:double.infinity,height:height,
      decoration:const BoxDecoration(gradient:LinearGradient(
        begin:Alignment.topLeft,end:Alignment.bottomRight,
        colors:[Color(0xFF3D3121), Color(0xFF20292A)])),
      child:imageUrl == null
        ? CustomPaint(painter:_BeerGlassPainter(style:style))
        : Image.network(imageUrl!, fit:BoxFit.cover,
          errorBuilder:(_,__,___)=>CustomPaint(painter:_BeerGlassPainter(style:style))),
    ),
  );
}

/// Ilustración de vaso pintada en Flutter: no necesita assets ni logotipos.
/// Cambia el tono según el estilo hasta que PEB aporte una foto de la cerveza.
class _BeerGlassPainter extends CustomPainter {
  const _BeerGlassPainter({this.style});
  final String? style;
  @override void paint(Canvas canvas,Size size){
    final s=(style??'').toLowerCase();
    final Color beer = s.contains('stout') || s.contains('porter')
      ? const Color(0xFF462419)
      : s.contains('amber') || s.contains('red') || s.contains('dubbel')
        || s.contains('märzen')
      ? const Color(0xFFAC511C)
      : s.contains('wheat') || s.contains('weiss') || s.contains('weizen')
        || s.contains('witbier')
      ? const Color(0xFFE9A83C)
      : s.contains('ipa')
      ? const Color(0xFFC87A18)
      : const Color(0xFFE1AE4F);
    canvas.save();
    final scale=(size.width/120).clamp(0.1,10.0)
      .clamp(0.0,size.height/122).toDouble();
    canvas.translate((size.width-120*scale)/2,(size.height-122*scale)/2);
    canvas.scale(scale);
    final glass=Path()
      ..moveTo(31,35)..lineTo(89,35)
      ..lineTo(83,103)..quadraticBezierTo(82,107,78,107)
      ..lineTo(42,107)..quadraticBezierTo(38,107,37,103)..close();
    canvas.drawOval(const Rect.fromLTWH(31,108,58,4),
      Paint()..color=Colors.black.withOpacity(.22));
    canvas.drawPath(glass,Paint()..color=beer);
    final liquidShade=Paint()..shader=LinearGradient(
      colors:[Colors.white.withOpacity(.18),Colors.transparent,
        Colors.black.withOpacity(.24)],stops:const [0,.28,1])
      .createShader(const Rect.fromLTWH(30,34,60,74));
    canvas.drawPath(glass,liquidShade);
    canvas.drawPath(glass,Paint()..color=const Color(0xFFFBF3DF).withOpacity(.65)
      ..style=PaintingStyle.stroke..strokeWidth=2);
    final foam=Paint()..color=const Color(0xFFF9E5BB);
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(30,31,60,14),
      const Radius.circular(7)),foam);
    for (final (x,y,r) in [(36.0,29.0,8.0),(48.0,24.0,10.0),
      (60.0,27.0,10.0),(73.0,24.0,9.0),(84.0,29.0,7.0)]) {
      canvas.drawCircle(Offset(x,y),r,foam);
    }
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(40,49,6,43),
      const Radius.circular(5)),Paint()..color=Colors.white.withOpacity(.22));
    final bubble=Paint()..color=Colors.white.withOpacity(.22);
    canvas.drawCircle(const Offset(55,76),2,bubble);
    canvas.drawCircle(const Offset(70,62),2.5,bubble);
    canvas.drawCircle(const Offset(62,90),1.6,bubble);
    canvas.restore();
  }
  @override bool shouldRepaint(covariant _BeerGlassPainter old)=>old.style!=style;
}

Widget beerButton(String title, VoidCallback? onTap, {bool filled=true,IconData? icon}) =>
  filled ? FilledButton.icon(
    style:FilledButton.styleFrom(backgroundColor:BeerPalette.gold,
      foregroundColor:BeerPalette.background,
      padding:const EdgeInsets.symmetric(vertical:13,horizontal:16)),
    onPressed:onTap, icon:Icon(icon ?? Icons.add_circle_outline, size:18),label:Text(title))
  : OutlinedButton.icon(
    style:OutlinedButton.styleFrom(foregroundColor:BeerPalette.gold,
      side:const BorderSide(color:BeerPalette.border),
      padding:const EdgeInsets.symmetric(vertical:13,horizontal:16)),
    onPressed:onTap,icon:Icon(icon ?? Icons.info_outline,size:18),label:Text(title));

ThemeData beerTheme(ThemeData base) => base.copyWith(
  scaffoldBackgroundColor:BeerPalette.background,
  colorScheme:const ColorScheme.dark(primary:BeerPalette.gold,
    secondary:BeerPalette.green,surface:BeerPalette.surface),
  appBarTheme:const AppBarTheme(backgroundColor:BeerPalette.background,
    foregroundColor:BeerPalette.cream,elevation:0),
  textTheme:base.textTheme.apply(bodyColor:BeerPalette.cream,
    displayColor:BeerPalette.cream),
  inputDecorationTheme:InputDecorationTheme(
    filled:true,fillColor:BeerPalette.surface2,
    border:OutlineInputBorder(borderRadius:BorderRadius.circular(14),
      borderSide:BorderSide.none)),
);
