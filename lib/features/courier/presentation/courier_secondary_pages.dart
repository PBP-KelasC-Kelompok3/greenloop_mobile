import 'dart:async';
import 'dart:convert';

import 'package:file_saver/file_saver.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../auth/presentation/auth_pages.dart'
    show WelcomePage, logoutResultMessage;
import '../../auth/services/auth_service.dart';
import '../../../shared/theme/greenloop_theme.dart';
import '../data/courier_service.dart';

// Halaman pendukung kurir dipisah agar tiap alur lebih mudah dirawat.
part 'courier_finish_pickup_page.dart';
part 'courier_recap_page.dart';
part 'courier_history_page.dart';
part 'courier_profile_page.dart';

const _green = GreenLoopColors.forest2;
const _bg = GreenLoopColors.mint;
const _accent = GreenLoopColors.accent;
const _danger = GreenLoopColors.red;
const _ink = GreenLoopColors.forest;
const _muted = GreenLoopColors.darkGreen;
