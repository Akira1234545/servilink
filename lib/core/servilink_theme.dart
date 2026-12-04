import 'package:material_ui/material_ui.dart';

const ink = Color(0xff102e30);
const lagoon = Color(0xff006057);
const mint = Color(0xffd8ede2);
const paper = Color(0xfff5f3eb);
const sand = Color(0xfff3d7ad);
const terracotta = Color(0xffa8422b);
const line = Color(0xffd9e1d8);

ThemeData servilinkTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: lagoon).copyWith(
    primary: lagoon,
    onPrimary: Colors.white,
    primaryContainer: mint,
    onPrimaryContainer: ink,
    secondary: terracotta,
    secondaryContainer: sand,
    onSecondaryContainer: ink,
    surface: const Color(0xfffffdf7),
    onSurface: ink,
    onSurfaceVariant: const Color(0xff465b58),
    outlineVariant: line,
  );
  final base = ThemeData(colorScheme: scheme, scaffoldBackgroundColor: paper);
  final border = OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: const BorderSide(color: line),
  );
  return base.copyWith(
    textTheme: base.textTheme.copyWith(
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
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: ink,
      foregroundColor: Colors.white,
      scrolledUnderElevation: 0,
      centerTitle: false,
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 70,
      backgroundColor: scheme.surface,
      indicatorColor: mint,
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: scheme.surface,
      indicatorColor: mint,
      selectedIconTheme: const IconThemeData(color: lagoon),
      selectedLabelTextStyle: const TextStyle(
        color: ink,
        fontWeight: FontWeight.w700,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      enabledBorder: border,
      border: border,
      filled: true,
      fillColor: scheme.surface,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 49),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: scheme.surface,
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
