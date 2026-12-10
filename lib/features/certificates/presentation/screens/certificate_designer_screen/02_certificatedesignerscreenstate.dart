part of '../certificate_designer_screen.dart';

class _CertificateDesignerScreenState extends State<CertificateDesignerScreen>
    with WidgetsBindingObserver {
  List<_DesignerField> _fields = [];
  List<String> _columns = [];
  Map<String, dynamic> _previewData = {};
  Map<String, dynamic> _projectSettings = {};
  Map<String, Object?>? _template;
  String? _selectedId;
  bool _loading = true;
  bool _saving = false;
  bool _hasUnsavedChanges = false;
  bool _isPopping = false;
  bool _fontSizeEditing = false;
  bool _fontSizeUndoCaptured = false;
  bool _elementsPanelHidden = false;
  bool _propertiesPanelHidden = false;
  Offset? _alignmentGuideCenter;
  bool _isFieldSnapped = false;
  bool _snapAxisX = false;
  bool _snapAxisY = false;
  bool _gridEnabled = true;
  bool _isPickingCanvasColor = false;
  Completer<String?>? _canvasColorPickCompleter;
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final FocusNode _canvasColorPickFocusNode = FocusNode(
    debugLabel: 'Canvas color picker',
  );
  final GlobalKey _canvasSamplingBoundaryKey = GlobalKey();
  List<_SpacingMeasurement> _spacingMeasurements = const [];
  final TransformationController _canvasTransformationController =
      TransformationController();
  String _saveLabel = 'Not saved';
  final Set<String> _loadedFontFamilies = {'Cairo'};
  String _projectFontFamily = 'Cairo';
  String? _projectFontId;
  Map<String, String> _fontIdsByFamily = {};
  Map<String, String> _fontFamiliesById = {};
  List<String> _fontFamilies = const ['Cairo', 'Arial', 'sans-serif'];
  final Set<String> _persistedFieldIds = {};
  double _zoom = 0.55;
  final List<List<_DesignerField>> _undoStack = [];
  final List<List<_DesignerField>> _redoStack = [];

  _DesignerField? get _selected =>
      _fields.where((field) => field.id == _selectedId).firstOrNull;
  double get _canvasWidth => _number(_template?['width'], 1000);
  double get _canvasHeight => _number(_template?['height'], 700);
  String get _templatePath => _template?['file_path'] as String? ?? '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    final pickerCompleter = _canvasColorPickCompleter;
    if (pickerCompleter != null && !pickerCompleter.isCompleted) {
      pickerCompleter.complete(null);
    }
    _canvasTransformationController.dispose();
    _canvasColorPickFocusNode.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _save();
    }
  }

  Future<void> _load() async {
    final rows = await widget.database.query(
      DatabaseTables.certificateFields,
      where: {'project_id': widget.projectId},
    );
    final records = await widget.database.query(
      DatabaseTables.records,
      where: {'project_id': widget.projectId},
    );
    final projects = await widget.database.query(
      DatabaseTables.projects,
      where: {'id': widget.projectId},
    );
    final projectTemplateId = projects.firstOrNull?['template_id'] as String?;
    final projectSettings = _decodeMap(projects.firstOrNull?['settings_json']);
    final layoutSettings = _decodeMap(projectSettings['layout']);
    final savedZoom = _number(
      layoutSettings['zoom'],
      _zoom,
    ).clamp(.4, 2.2).toDouble();
    final projectFontId = projectSettings['font_id']?.toString();
    final projectFonts = projectFontId == null
        ? const <Map<String, Object?>>[]
        : await widget.database.query(
            DatabaseTables.fonts,
            where: {'id': projectFontId},
          );
    final fontRows = await widget.database.query(DatabaseTables.fonts);
    final fontIdsByFamily = <String, String>{};
    final fontFamiliesById = <String, String>{};
    for (final font in fontRows) {
      final id = font['id']?.toString();
      final family = font['family']?.toString().trim();
      if (id == null || id.isEmpty || family == null || family.isEmpty) {
        continue;
      }
      fontIdsByFamily[family] = id;
      fontFamiliesById[id] = family;
    }
    await _registerImportedFonts(fontRows);
    final templates = projectTemplateId == null
        ? <Map<String, Object?>>[]
        : await widget.database.query(
            DatabaseTables.templates,
            where: {'id': projectTemplateId},
          );
    final templateRow = templates.firstOrNull;
    final template = templateRow == null
        ? null
        : Map<String, Object?>.from(templateRow);
    final columns = <String>{};
    Map<String, dynamic> preview = {};
    for (final row in records) {
      final raw = row['data_json'];
      if (raw is String) {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          final data = Map<String, dynamic>.from(decoded);
          columns.addAll(data.keys);
          if (preview.isEmpty) preview = data;
        }
      }
    }
    if (!mounted) return;
    setState(() {
      _columns = columns.toList()..sort();
      _previewData = preview;
      _projectSettings = projectSettings;
      _gridEnabled = layoutSettings['grid_enabled'] is bool
          ? layoutSettings['grid_enabled'] as bool
          : true;
      _projectFontId = projectFontId;
      _fontIdsByFamily = fontIdsByFamily;
      _fontFamiliesById = fontFamiliesById;
      _template = template;
      _projectFontFamily =
          projectFonts.firstOrNull?['family']?.toString() ?? 'Cairo';
      _fontFamilies = {
        'Cairo',
        'Arial',
        'sans-serif',
        for (final font in fontRows)
          if (font['family']?.toString().trim().isNotEmpty ?? false)
            font['family']!.toString(),
        _projectFontFamily,
      }.toList();
      _persistedFieldIds
        ..clear()
        ..addAll(rows.map((row) => row['id']!.toString()));
      final loadedFields = sortCertificateFieldsByLayerOrder(rows).map((row) {
        final field = _DesignerField.fromRow(row);
        return field.copyWith(
          fontFamily: _fontFamiliesById[field.fontId] ?? field.fontFamily,
          fontId:
              field.fontId ??
              _fontIdsByFamily[field.fontFamily] ??
              _projectFontId,
        );
      }).toList();
      _fields = [
        for (var index = 0; index < loadedFields.length; index++)
          loadedFields[index].copyWith(layerOrder: index),
      ];
      _zoom = savedZoom;
      _undoStack
        ..clear()
        ..add(List<_DesignerField>.from(_fields));
      _hasUnsavedChanges = false;
      _loading = false;
    });
    if (template != null) _syncTemplateDimensions(template);
  }

  Future<void> _syncTemplateDimensions(Map<String, Object?> template) async {
    try {
      final bytes = await readTemplateBytes(
        template['file_path']?.toString() ?? '',
      );
      if (bytes == null || bytes.isEmpty) return;
      final dimensions = TemplateImageDimensions.fromBytes(bytes);
      if (!mounted || !identical(_template, template)) return;
      setState(() {
        _template = {
          ...template,
          'width': dimensions.width,
          'height': dimensions.height,
        };
      });
    } on FormatException {
      // Keep saved dimensions if an existing background cannot be decoded.
    } on Object {
      // File reads can fail after the designer has already loaded its template.
    }
  }

  Future<void> _registerImportedFonts(List<Map<String, Object?>> rows) async {
    final loadersByFamily = <String, FontLoader>{};
    for (final row in rows) {
      final family = row['family']?.toString().trim();
      if (family == null ||
          family.isEmpty ||
          _loadedFontFamilies.contains(family)) {
        continue;
      }
      final storedBytes = row['font_bytes'];
      final path = row['file_path']?.toString().trim() ?? '';
      final bytes = storedBytes is List
          ? List<int>.from(storedBytes)
          : await readTemplateBytes(path);
      if (bytes == null || bytes.isEmpty) continue;
      (loadersByFamily[family] ??= FontLoader(
        family,
      )).addFont(Future.value(ByteData.sublistView(Uint8List.fromList(bytes))));
    }
    for (final entry in loadersByFamily.entries) {
      try {
        await entry.value.load();
        _loadedFontFamilies.add(entry.key);
      } on Object {
        // Keep the font selectable for PDF fallback even when Flutter cannot
        // load its format; one invalid font must not block the designer.
      }
    }
  }

  Future<void> _addField() async {
    final source = await showDialog<String>(
      context: context,
      builder: (context) => _ColumnPicker(columns: _columns),
    );
    if (source == null || !mounted) return;
    final id = 'field-${DateTime.now().microsecondsSinceEpoch}';
    final field = _DesignerField(
      id: id,
      className: canonicalFieldClassId(source),
      source: source,
      x: ((_canvasWidth - 420) / 2).clamp(0, _canvasWidth - 120).toDouble(),
      y: (100 + (_fields.length * 70)).clamp(0, _canvasHeight - 64).toDouble(),
      width: 420.clamp(120, _canvasWidth).toDouble(),
      height: 64.clamp(40, _canvasHeight).toDouble(),
      fontSize: 28,
      color: '#20332B',
      fontFamily: _projectFontFamily,
      fontId: _projectFontId,
      layerOrder: _fields.length,
    );
    await widget.database.insert(
      DatabaseTables.certificateFields,
      field.toRow(widget.projectId, DateTime.now().toUtc().toIso8601String()),
    );
    _persistedFieldIds.add(id);
    if (!mounted) return;
    _updateFields([..._fields, field]);
    setState(() => _selectedId = id);
  }

  void _toggleDesignerVisible(String id) {
    final field = _fields.firstWhere((item) => item.id == id);
    _replaceField(field.copyWith(designerVisible: !field.designerVisible));
  }

  void _moveLayer(String id, int direction) {
    final index = _fields.indexWhere((field) => field.id == id);
    final target = index + direction;
    if (index < 0 || target < 0 || target >= _fields.length) return;
    final next = List<_DesignerField>.from(_fields);
    final moved = next.removeAt(index);
    next.insert(target, moved);
    _updateFields([
      for (var i = 0; i < next.length; i++) next[i].copyWith(layerOrder: i),
    ]);
  }

  Future<void> _applyPositionSize(_PositionSizeResult result) async {
    _replaceField(result.field);
    final nextSettings = Map<String, dynamic>.from(_projectSettings);
    final layout = Map<String, dynamic>.from(_decodeMap(nextSettings['layout']))
      ..['nudge_step'] = result.nudgeStep;
    nextSettings['layout'] = layout;
    _projectSettings = nextSettings;
    await _save(force: true);
  }

  void _nudgeSelected(Offset direction) {
    final field = _selected;
    if (field == null) return;
    final step = _number(
      _decodeMap(_projectSettings['layout'])['nudge_step'],
      1,
    ).clamp(0, double.infinity).toDouble();
    _replaceField(
      field.copyWith(
        x: (field.x + direction.dx * step)
            .clamp(0, math.max(0, _canvasWidth - field.width))
            .toDouble(),
        y: (field.y + direction.dy * step)
            .clamp(0, math.max(0, _canvasHeight - field.height))
            .toDouble(),
      ),
    );
  }

  Future<void> _deleteSelected() async {
    final selected = _selected;
    if (selected == null) return;
    await widget.database.delete(DatabaseTables.certificateFields, selected.id);
    _persistedFieldIds.remove(selected.id);
    if (!mounted) return;
    final remainingFields = _fields
        .where((field) => field.id != selected.id)
        .toList();
    _updateFields([
      for (var index = 0; index < remainingFields.length; index++)
        remainingFields[index].copyWith(layerOrder: index),
    ]);
    setState(() => _selectedId = null);
  }

  Future<void> _addStaticText() async {
    final controller = TextEditingController();
    final text = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.l10n.text('Static text')),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLines: 3,
          decoration: InputDecoration(labelText: context.l10n.text('Text')),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(context.l10n.text('Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: Text(context.l10n.text('Add')),
          ),
        ],
      ),
    );
    controller.dispose();
    if (text == null || text.isEmpty || !mounted) return;
    final id = 'static-${DateTime.now().microsecondsSinceEpoch}';
    final field = _DesignerField(
      id: id,
      className: '__static_text__',
      source: '',
      text: text,
      x: ((_canvasWidth - 420) / 2).clamp(0, _canvasWidth - 120).toDouble(),
      y: (100 + (_fields.length * 70)).clamp(0, _canvasHeight - 64).toDouble(),
      width: 420.clamp(120, _canvasWidth).toDouble(),
      height: 64.clamp(40, _canvasHeight).toDouble(),
      fontSize: 28,
      color: '#20332B',
      fontFamily: _projectFontFamily,
      fontId: _projectFontId,
      layerOrder: _fields.length,
    );
    await widget.database.insert(
      DatabaseTables.certificateFields,
      field.toRow(widget.projectId, DateTime.now().toUtc().toIso8601String()),
    );
    _persistedFieldIds.add(id);
    if (!mounted) return;
    _updateFields([..._fields, field]);
    setState(() => _selectedId = id);
  }

  Future<void> _addQrField() async {
    final id = 'qr-${DateTime.now().microsecondsSinceEpoch}';
    const size = 220.0;
    final field = _DesignerField(
      id: id,
      className: 'qr_code',
      source: '',
      x: (_canvasWidth - size - 40).clamp(0, _canvasWidth - size).toDouble(),
      y: (_canvasHeight - size - 40).clamp(0, _canvasHeight - size).toDouble(),
      width: size,
      height: size,
      fontSize: 0,
      color: '#000000',
      qr: true,
      layerOrder: _fields.length,
    );
    await widget.database.insert(
      DatabaseTables.certificateFields,
      field.toRow(widget.projectId, DateTime.now().toUtc().toIso8601String()),
    );
    _persistedFieldIds.add(id);
    if (!mounted) return;
    _updateFields([..._fields, field]);
    setState(() => _selectedId = id);
  }

  Future<void> _save({bool force = false}) async {
    if (_saving || _loading || (!_hasUnsavedChanges && !force)) return;
    setState(() {
      _saving = true;
      _saveLabel = 'Saving...';
    });
    final now = DateTime.now().toUtc().toIso8601String();
    widget.database.beginBatch();
    try {
      final currentFieldIds = _fields.map((field) => field.id).toSet();
      for (final field in _fields) {
        final row = field.toRow(widget.projectId, now);
        if (_persistedFieldIds.contains(field.id)) {
          await widget.database.update(
            DatabaseTables.certificateFields,
            field.id,
            row,
          );
        } else {
          await widget.database.insert(DatabaseTables.certificateFields, row);
        }
      }
      for (final id in _persistedFieldIds.difference(currentFieldIds)) {
        await widget.database.delete(DatabaseTables.certificateFields, id);
      }
      final nextLayout =
          Map<String, dynamic>.from(_decodeMap(_projectSettings['layout']))
            ..addAll({
              'canvas_width': _canvasWidth,
              'canvas_height': _canvasHeight,
              'grid_enabled': _gridEnabled,
              'updated_by': 'designer',
              'zoom': _zoom,
              'nudge_step': _number(
                _decodeMap(_projectSettings['layout'])['nudge_step'],
                1,
              ).clamp(0, double.infinity).toDouble(),
            });
      final nextSettings = Map<String, dynamic>.from(_projectSettings)
        ..['layout'] = nextLayout;
      await widget.database.update(DatabaseTables.projects, widget.projectId, {
        'settings_json': jsonEncode(nextSettings),
        'updated_at': now,
      });
      _projectSettings = nextSettings;
      _persistedFieldIds
        ..clear()
        ..addAll(currentFieldIds);
    } finally {
      await widget.database.endBatch();
    }
    if (!mounted) return;
    setState(() {
      _saving = false;
      _hasUnsavedChanges = false;
      _saveLabel = 'Saved';
    });
  }

  Future<void> _saveBeforeExit() async {
    if (_isPopping) return;
    _isPopping = true;
    await _save();
    if (mounted) Navigator.of(context).pop();
  }

  void _changeZoom(double value) {
    setState(() {
      _zoom = value.clamp(.4, 2.2).toDouble();
      _hasUnsavedChanges = true;
      _saveLabel = 'Unsaved changes';
    });
  }

  void _toggleGrid() {
    setState(() {
      _gridEnabled = !_gridEnabled;
      _hasUnsavedChanges = true;
      _saveLabel = 'Unsaved changes';
    });
  }

  void _selectField(String id, {bool closeElementsDrawer = false}) {
    if (!_fields.any((field) => field.id == id)) return;
    if (_selectedId != id) setState(() => _selectedId = id);
    if (closeElementsDrawer) Navigator.of(context).pop();
  }

  void _startFieldDrag(String id) {
    final field = _fields.firstWhere((item) => item.id == id);
    setState(() {
      _selectedId = id;
      _isFieldSnapped = false;
      _snapAxisX = false;
      _snapAxisY = false;
      _spacingMeasurements = const [];
      _alignmentGuideCenter = Offset(
        field.x + field.width / 2,
        field.y + field.height / 2,
      );
    });
  }

  void _moveField(String id, Offset delta) {
    final field = _fields.firstWhere((item) => item.id == id);
    final effectiveZoom =
        _zoom * _canvasTransformationController.value.getMaxScaleOnAxis();
    final resolution = _DesignerSnapEngine.resolve(
      moving: field,
      fields: _fields.where((item) => item.designerVisible).toList(),
      canvasSize: Size(_canvasWidth, _canvasHeight),
      delta: delta,
      effectiveZoom: effectiveZoom,
    );
    final nextX = resolution.position.dx;
    final nextY = resolution.position.dy;
    final nextGuideCenter = Offset(
      nextX + field.width / 2,
      nextY + field.height / 2,
    );
    final nextIsSnapped = resolution.snappedX || resolution.snappedY;
    final enteredSnapAxis =
        (resolution.snappedX && !_snapAxisX) ||
        (resolution.snappedY && !_snapAxisY);
    final feedbackChanged =
        _alignmentGuideCenter != nextGuideCenter ||
        _isFieldSnapped != nextIsSnapped ||
        _snapAxisX != resolution.snappedX ||
        _snapAxisY != resolution.snappedY ||
        !listEquals(_spacingMeasurements, resolution.spacingMeasurements);
    _alignmentGuideCenter = nextGuideCenter;
    _isFieldSnapped = nextIsSnapped;
    _snapAxisX = resolution.snappedX;
    _snapAxisY = resolution.snappedY;
    _spacingMeasurements = resolution.spacingMeasurements;
    if (enteredSnapAxis) unawaited(HapticFeedback.selectionClick());
    final next = field.copyWith(x: nextX, y: nextY);
    final fieldsBeforeMove = _fields;
    _replaceField(next);
    if (feedbackChanged && identical(fieldsBeforeMove, _fields)) {
      setState(() {});
    }
  }

  void _endFieldDrag() {
    if (_alignmentGuideCenter == null) return;
    setState(() {
      _alignmentGuideCenter = null;
      _isFieldSnapped = false;
      _snapAxisX = false;
      _snapAxisY = false;
      _spacingMeasurements = const [];
    });
  }

  void _resizeField(
    String id,
    Offset delta, {
    required bool fromLeft,
    required bool fromTop,
  }) {
    final field = _fields.firstWhere((item) => item.id == id);
    final dx = delta.dx;
    final dy = delta.dy;
    if (field.qr) {
      final horizontalDelta = fromLeft ? -dx : dx;
      final verticalDelta = fromTop ? -dy : dy;
      final sizeDelta = horizontalDelta.abs() >= verticalDelta.abs()
          ? horizontalDelta
          : verticalDelta;
      final maxWidth = fromLeft
          ? field.x + field.width
          : _canvasWidth - field.x;
      final maxHeight = fromTop
          ? field.y + field.height
          : _canvasHeight - field.y;
      final maxSize = math.max(1.0, math.min(maxWidth, maxHeight));
      final minimumSize = math.min(
        maxSize,
        certificateMinimumQrFieldSize(
          matrixWidth: certificateQrSizingReferenceMatrixWidth,
          canvasWidth: _canvasWidth,
          canvasHeight: _canvasHeight,
        ),
      );
      final size = (field.width + sizeDelta)
          .clamp(minimumSize, maxSize)
          .toDouble();
      final x = fromLeft ? field.x + field.width - size : field.x;
      final y = fromTop ? field.y + field.height - size : field.y;
      _replaceField(field.copyWith(x: x, y: y, width: size, height: size));
      return;
    }
    var x = field.x;
    var y = field.y;
    var width = field.width;
    var height = field.height;
    if (fromLeft) {
      final nextX = (x + dx).clamp(0, x + width - 100).toDouble();
      width -= nextX - x;
      x = nextX;
    } else {
      width = (width + dx).clamp(100, _canvasWidth - x).toDouble();
    }
    if (fromTop) {
      final nextY = (y + dy).clamp(0, y + height - 40).toDouble();
      height -= nextY - y;
      y = nextY;
    } else {
      height = (height + dy).clamp(40, _canvasHeight - y).toDouble();
    }
    _replaceField(field.copyWith(x: x, y: y, width: width, height: height));
  }

  void _replaceField(_DesignerField field) {
    field = field.copyWith(fontId: _fontIdsByFamily[field.fontFamily]);
    if (!field.qr && field.fontSize > 0) {
      final minimumHeight = field.fontSize + 20;
      field = field.copyWith(
        height: math
            .max(field.height, minimumHeight)
            .clamp(40, math.max(40, _canvasHeight - field.y))
            .toDouble(),
      );
    }
    _updateFields(
      _fields.map((item) => item.id == field.id ? field : item).toList(),
    );
  }

  void _setFontSizeEditing(bool editing) {
    _fontSizeEditing = editing;
    if (editing) _fontSizeUndoCaptured = false;
  }

  Future<String?> _pickCanvasColor() {
    final activeCompleter = _canvasColorPickCompleter;
    if (activeCompleter != null && !activeCompleter.isCompleted) {
      return activeCompleter.future;
    }
    final completer = Completer<String?>();
    setState(() {
      _isPickingCanvasColor = true;
      _canvasColorPickCompleter = completer;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _isPickingCanvasColor) {
        _canvasColorPickFocusNode.requestFocus();
      }
    });
    return completer.future;
  }

  Future<void> _pickColorAtCanvasPosition(Offset position) async {
    final field = _topmostDesignerFieldAt(_fields, position);
    if (field != null && !field.qr) {
      final fieldColor = normalizeDesignerHex(field.color);
      if (fieldColor != null) {
        _finishCanvasColorPick(fieldColor);
        return;
      }
    }

    final boundaryContext = _canvasSamplingBoundaryKey.currentContext;
    final renderObject = boundaryContext?.findRenderObject();
    if (renderObject is! RenderRepaintBoundary) {
      _finishCanvasColorPick(null);
      return;
    }
    final sampler = widget.colorSampler ?? sampleDesignerColor;
    String? sampledColor;
    try {
      sampledColor = await sampler(renderObject, position);
    } on Object {
      sampledColor = null;
    }
    _finishCanvasColorPick(sampledColor);
  }

  _DesignerField? _topmostDesignerFieldAt(
    List<_DesignerField> fields,
    Offset position,
  ) {
    // _Canvas paints later fields above earlier ones; hit-test in that same
    // reverse paint order so the eyedropper follows the visible z-order.
    for (final field in fields.reversed.where((item) => item.designerVisible)) {
      final bounds = Rect.fromLTWH(field.x, field.y, field.width, field.height);
      if (bounds.contains(position)) return field;
    }
    return null;
  }

  void _finishCanvasColorPick(String? color) {
    final completer = _canvasColorPickCompleter;
    if (completer == null || completer.isCompleted) return;
    _canvasColorPickFocusNode.unfocus();
    setState(() {
      _isPickingCanvasColor = false;
      _canvasColorPickCompleter = null;
    });
    completer.complete(color);
  }

  void _cancelCanvasColorPick() => _finishCanvasColorPick(null);

  void _updateFields(List<_DesignerField> next) {
    if (_sameFields(_fields, next)) return;
    if (_fontSizeEditing) {
      if (!_fontSizeUndoCaptured) {
        _undoStack.add(List<_DesignerField>.from(_fields));
        _fontSizeUndoCaptured = true;
      }
    } else {
      _undoStack.add(List<_DesignerField>.from(_fields));
    }
    _redoStack.clear();
    setState(() {
      _fields = next;
      _hasUnsavedChanges = true;
      _saveLabel = 'Unsaved changes';
    });
  }

  void _undo() {
    if (_undoStack.length <= 1) return;
    _redoStack.add(List<_DesignerField>.from(_fields));
    setState(() {
      _fields = List<_DesignerField>.from(_undoStack.removeLast());
      _hasUnsavedChanges = true;
      _selectedId = _fields.any((field) => field.id == _selectedId)
          ? _selectedId
          : null;
      _saveLabel = 'Unsaved changes';
    });
  }

  void _redo() {
    if (_redoStack.isEmpty) return;
    final next = _redoStack.removeLast();
    _undoStack.add(List<_DesignerField>.from(_fields));
    setState(() {
      _fields = List<_DesignerField>.from(next);
      _hasUnsavedChanges = true;
      _saveLabel = 'Unsaved changes';
    });
  }

  KeyEventResult _handleDesignerKeyEvent(FocusNode _, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;

    final focusedContext = FocusManager.instance.primaryFocus?.context;
    final editingText =
        focusedContext?.findAncestorWidgetOfExactType<EditableText>() != null ||
        focusedContext?.findAncestorWidgetOfExactType<TextField>() != null;
    if (editingText) {
      return KeyEventResult.ignored;
    }

    final keyboard = HardwareKeyboard.instance;
    if (!keyboard.isControlPressed && !keyboard.isMetaPressed) {
      return KeyEventResult.ignored;
    }

    if (event.logicalKey == LogicalKeyboardKey.keyZ) {
      if (keyboard.isShiftPressed) {
        _redo();
      } else {
        _undo();
      }
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.keyY &&
        !keyboard.isShiftPressed) {
      _redo();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  bool _sameFields(List<_DesignerField> left, List<_DesignerField> right) =>
      left.length == right.length &&
      left.asMap().entries.every((entry) => entry.value == right[entry.key]);

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final screenWidth = MediaQuery.sizeOf(context).width;
    final useElementsDrawer = screenWidth < AppBreakpoints.desktop;
    final useBottomPropertiesBar = screenWidth < AppBreakpoints.desktop;
    final compactToolbar = screenWidth < AppBreakpoints.tablet;
    final canUndo = !_saving && _undoStack.length > 1;
    final canRedo = !_saving && _redoStack.isNotEmpty;
    final elementsPanel = _ElementsPanel(
      columns: _columns,
      fields: _fields,
      selectedId: _selectedId,
      hidden: !useElementsDrawer && _elementsPanelHidden,
      drawerMode: useElementsDrawer,
      onDismiss: () {
        if (useElementsDrawer) {
          _scaffoldKey.currentState?.closeDrawer();
        } else {
          setState(() => _elementsPanelHidden = true);
        }
      },
      onAdd: _addField,
      onAddStaticText: _addStaticText,
      onAddQr: _addQrField,
      onToggleVisible: _toggleDesignerVisible,
      onMoveLayer: _moveLayer,
      onDelete: (id) async {
        if (_selectedId != id) setState(() => _selectedId = id);
        await _deleteSelected();
      },
      onSelect: (id) {
        _selectField(id, closeElementsDrawer: useElementsDrawer);
      },
    );
    final propertiesPanel = _PropertiesPanel(
      field: _selected,
      columns: _columns,
      fontFamilies: _fontFamilies,
      defaultFontFamily: _projectFontFamily,
      hidden: _propertiesPanelHidden,
      bottomBarMode: useBottomPropertiesBar,
      onDismiss: () => setState(() => _propertiesPanelHidden = true),
      onChanged: _replaceField,
      onApplyPositionSize: _applyPositionSize,
      onNudge: _nudgeSelected,
      canvasWidth: _canvasWidth,
      canvasHeight: _canvasHeight,
      canvasDpi: _number(_template?['dpi'], 96),
      nudgeStep: _number(
        _decodeMap(_projectSettings['layout'])['nudge_step'],
        1,
      ).clamp(0, double.infinity).toDouble(),
      onPickCanvasColor: _pickCanvasColor,
      onFontSizeEditingChanged: _setFontSizeEditing,
    );
    final canvas = _template == null
        ? const Center(
            child: Text('Select a template before designing this certificate.'),
          )
        : _Canvas(
            fields: _fields.where((item) => item.designerVisible).toList(),
            selectedId: _selectedId,
            previewData: _previewData,
            templatePath: _templatePath,
            canvasWidth: _canvasWidth,
            canvasHeight: _canvasHeight,
            zoom: _zoom,
            gridEnabled: _gridEnabled,
            samplingBoundaryKey: _canvasSamplingBoundaryKey,
            colorPicking: _isPickingCanvasColor,
            colorPickFocusNode: _canvasColorPickFocusNode,
            transformationController: _canvasTransformationController,
            alignmentGuideCenter: _alignmentGuideCenter,
            alignmentGuidesSnapped: _isFieldSnapped,
            spacingMeasurements: _spacingMeasurements,
            fontFamilies: _fontFamilies,
            fieldRenderer: widget.fieldRenderer,
            onSelect: _selectField,
            onMove: _moveField,
            onDragStart: _startFieldDrag,
            onDragEnd: _endFieldDrag,
            onResize: _resizeField,
            onPickColorAt: _pickColorAtCanvasPosition,
            onCancelColorPick: _cancelCanvasColorPick,
          );
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _saveBeforeExit();
      },
      child: Shortcuts(
        shortcuts: const {
          SingleActivator(LogicalKeyboardKey.keyS, control: true):
              _SaveIntent(),
          SingleActivator(LogicalKeyboardKey.keyS, meta: true): _SaveIntent(),
        },
        child: Actions(
          actions: {
            _SaveIntent: CallbackAction<_SaveIntent>(
              onInvoke: (_) {
                _save(force: true);
                return null;
              },
            ),
          },
          child: Focus(
            autofocus: true,
            onKeyEvent: _handleDesignerKeyEvent,
            child: Scaffold(
              key: _scaffoldKey,
              drawer: useElementsDrawer
                  ? Drawer(
                      width: math.min(360.0, screenWidth * .92).toDouble(),
                      child: SafeArea(child: elementsPanel),
                    )
                  : null,
              body: AppPageTable(
                header: AppPageHeader(
                  title: context.l10n.text('Design · ${widget.projectName}'),
                  subtitle: context.l10n.text(
                    'Place fields on the certificate canvas.',
                  ),
                  icon: Icons.design_services_outlined,
                  actions: [
                    if (useElementsDrawer)
                      Builder(
                        builder: (context) => IconButton(
                          tooltip: context.l10n.text('Elements'),
                          icon: Transform.flip(
                            flipX:
                                Directionality.of(context) == TextDirection.rtl,
                            child: const Icon(CupertinoIcons.sidebar_left),
                          ),
                          onPressed: () => Scaffold.of(context).openDrawer(),
                        ),
                      ),
                    if (!useElementsDrawer && _elementsPanelHidden)
                      IconButton(
                        key: const ValueKey('designer-elements-panel-reopen'),
                        tooltip: context.l10n.text('Show elements panel'),
                        icon: Transform.flip(
                          flipX:
                              Directionality.of(context) == TextDirection.rtl,
                          child: const Icon(CupertinoIcons.sidebar_left),
                        ),
                        onPressed: () =>
                            setState(() => _elementsPanelHidden = false),
                      ),
                    IconButton(
                      key: const ValueKey('designer-save'),
                      tooltip: context.l10n.text(_saveLabel),
                      onPressed: _saving || _loading
                          ? null
                          : () => _save(force: true),
                      icon: Icon(
                        _saving
                            ? Icons.sync
                            : _saveLabel == 'Saved'
                            ? Icons.cloud_done_outlined
                            : Icons.save_outlined,
                      ),
                    ),
                    Container(
                      key: const ValueKey('designer-history-controls'),
                      decoration: BoxDecoration(
                        color: context.themeSurface,
                        border: Border.all(color: context.themeBorder),
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            key: const ValueKey('designer-undo'),
                            tooltip: context.l10n.text('Undo'),
                            visualDensity: VisualDensity.compact,
                            onPressed: canUndo ? _undo : null,
                            icon: const Icon(CupertinoIcons.arrow_uturn_right),
                          ),
                          IconButton(
                            key: const ValueKey('designer-redo'),
                            tooltip: context.l10n.text('Redo'),
                            visualDensity: VisualDensity.compact,
                            onPressed: canRedo ? _redo : null,
                            icon: const Icon(CupertinoIcons.arrow_uturn_left),
                          ),
                        ],
                      ),
                    ),
                    if (_propertiesPanelHidden)
                      IconButton(
                        key: const ValueKey('designer-properties-panel-reopen'),
                        tooltip: context.l10n.text('Show properties panel'),
                        icon: useBottomPropertiesBar
                            ? const Icon(Icons.tune_rounded)
                            : Transform.flip(
                                flipX:
                                    Directionality.of(context) ==
                                    TextDirection.ltr,
                                child: const Icon(CupertinoIcons.sidebar_left),
                              ),
                        onPressed: () =>
                            setState(() => _propertiesPanelHidden = false),
                      ),
                    IconButton(
                      key: const ValueKey('toggle-grid'),
                      tooltip: context.l10n.text(
                        _gridEnabled ? 'Hide grid' : 'Show grid',
                      ),
                      onPressed: _toggleGrid,
                      icon: Icon(
                        _gridEnabled
                            ? Icons.grid_on_rounded
                            : Icons.grid_off_rounded,
                      ),
                    ),
                    IconButton(
                      tooltip: context.l10n.text('Zoom out'),
                      onPressed: () => _changeZoom(_zoom - .1),
                      icon: const Icon(Icons.remove),
                    ),
                    IconButton(
                      tooltip: context.l10n.text('Zoom in'),
                      onPressed: () => _changeZoom(_zoom + .1),
                      icon: const Icon(Icons.add),
                    ),
                    IconButton(
                      tooltip: context.l10n.text('back'),
                      onPressed: _saveBeforeExit,
                      icon: Icon(
                        Directionality.of(context) == TextDirection.rtl
                            ? Icons.arrow_forward
                            : Icons.arrow_back,
                      ),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          if (!useElementsDrawer && !_elementsPanelHidden)
                            SizedBox(width: 230, child: elementsPanel),
                          Expanded(
                            child: Container(
                              color: context.themeBackground,
                              padding: EdgeInsets.all(
                                compactToolbar ? AppSpacing.sm : AppSpacing.lg,
                              ),
                              child: canvas,
                            ),
                          ),
                          if (!useBottomPropertiesBar &&
                              !_propertiesPanelHidden)
                            SizedBox(width: 270, child: propertiesPanel),
                        ],
                      ),
                    ),
                    if (useBottomPropertiesBar && !_propertiesPanelHidden)
                      propertiesPanel,
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Map<String, dynamic> _decodeMap(Object? raw) =>
      raw is String && raw.isNotEmpty
      ? Map<String, dynamic>.from(jsonDecode(raw) as Map)
      : <String, dynamic>{};
  double _number(Object? value, double fallback) =>
      value is num ? value.toDouble() : double.tryParse('$value') ?? fallback;
}
