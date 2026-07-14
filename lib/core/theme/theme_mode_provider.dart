import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Varsayılan olarak sistem temasını takip eder; profil ekranındaki
/// koyu/aydınlık mod anahtarına basılınca elle light/dark'a sabitlenir.
final themeModeProvider = StateProvider<ThemeMode>((ref) => ThemeMode.system);
