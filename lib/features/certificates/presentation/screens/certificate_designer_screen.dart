import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/cupertino.dart';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter/services.dart';

import '../../../../config/localization/app_localizations.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/database/database_tables.dart';
import '../../../../shared/themes/app_colors.dart';
import '../../../../shared/themes/app_spacing.dart';
import '../../../../shared/utils/field_identifier.dart';
import '../../../../shared/widgets/design_system.dart';
import '../../../templates/data/services/template_image_dimensions.dart';
import '../../../templates/presentation/template_file_support.dart';
import '../../data/services/template_bytes.dart';
import '../../domain/utils/certificate_field_layer_order.dart';
// import '../../domain/utils/certificate_text_case.dart';
import '../utils/designer_color_sampling.dart';
import '../utils/recent_designer_color_store.dart';
import '../widgets/certificate_canvas_visual.dart';

part '../widgets/elements_panel.dart';
part '../widgets/designer_canvas.dart';
part '../widgets/designer_smart_guides.dart';
part '../widgets/designer_color_picker.dart';
part '../widgets/advanced_designer_color_dialog.dart';
part '../widgets/properties_panel.dart';
part '../widgets/position_size_dialog.dart';
part '../widgets/column_picker.dart';

part 'certificate_designer_screen/01_certificatedesignerscreen.dart';
part 'certificate_designer_screen/02_certificatedesignerscreenstate.dart';
part 'certificate_designer_screen/03_designerfield.dart';

typedef DesignerCanvasColorSampler =
    Future<String?> Function(RenderRepaintBoundary boundary, Offset position);
