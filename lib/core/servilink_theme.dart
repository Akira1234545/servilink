import 'package:material_ui/material_ui.dart';

const ink = Color(0xff10261f);
const lagoon = Color(0xff65deb2);
const mint = Color(0xffc3e9dd);
const paper = Color(0xff09151c);
const petrolGlass = Color(0xff203842);
const petrolLight = Color(0xff296a6b);
const sand = Color(0xfff9d590);
const terracotta = Color(0xffffafab);
const line = Color(0x55c3e9dd);

ThemeData servilinkTheme() {
  final scheme =
      ColorScheme.fromSeed(
        seedColor: mint,
        brightness: Brightness.dark,
      ).copyWith(
        primary: lagoon,
        onPrimary: ink,
        primaryContainer: const Color(0xff18443a),
        onPrimaryContainer: lagoon,
        secondary: mint,
        secondaryContainer: const Color(0xff24434a),
        onSecondaryContainer: const Color(0xffdff8f2),
        surface: const Color(0xff13252e),
        onSurface: const Color(0xfff2fbf8),
        onSurfaceVariant: const Color(0xffbdcec9),
        outlineVariant: line,
      );
  final base = ThemeData(
    brightness: Brightness.dark,
    colorScheme: scheme,
    scaffoldBackgroundColor: paper,
  );
  final border = OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: const BorderSide(color: line),
  );
  return base.copyWith(
    textTheme: base.textTheme
        .copyWith(
          headlineLarge: const TextStyle(
            fontSize: 34,
            fontWeight: FontWeight.w800,
            letterSpacing: -1.1,
          ),
          headlineSmall: const TextStyle(
            fontSize: 25,
            fontWeight: FontWeight.w800,
            letterSpacing: -.55,
          ),
          titleLarge: const TextStyle(
            fontSize: 21,
            fontWeight: FontWeight.w800,
            letterSpacing: -.4,
          ),
          titleMedium: const TextStyle(fontWeight: FontWeight.w700),
        )
        .apply(bodyColor: scheme.onSurface, displayColor: scheme.onSurface),
    appBarTheme: const AppBarTheme(
      backgroundColor: Color(0xb009151c),
      foregroundColor: Colors.white,
      scrolledUnderElevation: 0,
      centerTitle: false,
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 70,
      backgroundColor: const Color(0xd610282e),
      indicatorColor: const Color(0xff21594d),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: Colors.transparent,
      indicatorColor: const Color(0xff21594d),
      selectedIconTheme: const IconThemeData(color: lagoon),
      selectedLabelTextStyle: const TextStyle(
        color: Color(0xfff2fbf8),
        fontWeight: FontWeight.w700,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      enabledBorder: border,
      border: border,
      filled: true,
      fillColor: const Color(0x7a09151c),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 49),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: const Color(0x99203842),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: line),
      ),
    ),
  );
}

class ServiLinkWordmark extends StatelessWidget {
  const ServiLinkWordmark({super.key});

  @override
  Widget build(BuildContext context) => const Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      DecoratedBox(
        decoration: BoxDecoration(
          color: mint,
          borderRadius: BorderRadius.all(Radius.circular(10)),
        ),
        child: Padding(
          padding: EdgeInsets.all(7),
          child: Icon(Icons.location_on_outlined, color: ink, size: 22),
        ),
      ),
      SizedBox(width: 10),
      Text(
        'ServiLink',
        style: TextStyle(
          color: Colors.white,
          fontSize: 22,
          letterSpacing: -.6,
          fontWeight: FontWeight.w800,
        ),
      ),
    ],
  );
}
