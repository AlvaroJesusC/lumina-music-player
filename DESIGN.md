# Design System — Spotify Mobile para `lumina_player` (Flutter)

> **Propósito:** Especificación visual oficial para migrar la UI de **`lumina_player`** (reproductor local de música en Flutter para Android/iOS) al lenguaje visual auténtico de **Spotify Mobile (Encore Design System)**.
> **Regla de arquitectura (`design-system-structure`):** Toda primitiva estética vive **exclusivamente dentro de `lib/theme/`**. Los widgets y pantallas fuera de `lib/theme/` **nunca** deben usar literales crudos (`Color(0xFF...)`, `Colors.*` salvo `transparent`, `BorderRadius.circular(n)`, `Duration(milliseconds: n)`, `Curves.*` ni `fontSize` sueltos sin escala). Siempre consumir tokens vía `LuminaColors.of(context)`, `LuminaShapes.of(context)`, `LuminaMotion.of(context)` y `LuminaHaptics.fire(context, ...)`.
> **Regla de alcance:** Migra únicamente la capa visual y de layout. **No** alteres `just_audio`, `audio_service`, `on_audio_query`, `CrossfadeEngine`, `EqualizerEngine`, `SleepTimerService`, `ServicioActualizador` ni la persistencia existente.

---

## 1. Tema Visual y Atmósfera (Spotify Mobile)

Spotify Mobile es una interfaz oscura inmersiva orientada 100% al consumo táctil (*thumb-first*). Envuelve al oyente en un lienzo casi negro (`#121212`) con superficies escalonadas en gris carbón (`#181818`, `#1F1F1F`, `#282828`) para que el color provenga casi exclusivamente de las **carátulas de las canciones/playlists**, los **gradientes ambientales** (`PlayerBackground`) y el **Verde Spotify (`#1ED760`)** reservado únicamente para acciones principales y estados activos.

**Principios clave:**
- **Oscuridad centrada en el contenido (*Content-First Darkness*):** El lienzo base en modo oscuro es `#121212` (en vez del azul frío `#0B0B0F` actual de Lumina). Las superficies son neutras/acromáticas para que las carátulas resalten.
- **Verde Spotify estrictamente funcional:** `#1ED760` solo aparece en el botón Play principal de playlists/listas, la pista actualmente en reproducción dentro de las listas, chips/filtros activos, íconos activos (Favorito, Shuffle, Repeat, Ecualizador) y barras/indicadores clave. Nunca como fondo decorativo de pantallas.
- **Geometría *Pill & Circle*:** Chips, buscadores y botones secundarios usan cápsulas (`9999`), los botones Play/Pause y avatares son círculos (`BoxShape.circle`), y las carátulas/tarjetas usan radios compactos de Spotify (`4dp`–`8dp`) en lugar de bordes ultra-redondeados (`22dp`–`28dp`).
- **Compresión oscura y densidad funcional:** Filas compactas, listas limpias sin tarjetas envolventes pesadas alrededor de cada canción, y jerarquía mediante contraste de peso tipográfico (`w700` vs `w400`) y grises (`#FFFFFF` vs `#B3B3B3`).
- **Compatibilidad Dual Theme (Dark + Light):** `LuminaApp` soporta cambio entre modo oscuro y claro vía `AppearanceSettings`. El modo oscuro es el principal (Spotify auténtico); `LuminaColors.light` debe mantenerse autorado a mano cumpliendo contraste WCAG AA (`>= 4.5:1`).

---

## 2. Mapeo Exacto de Colores (`lib/theme/lumina_primitives.dart` → `lib/theme/lumina_colors.dart`)

### 2.1 Paleta Oficial Spotify (Tier 1 — Solo en `LuminaPrimitives`)
Todos los valores hexadecimales del sistema Spotify (conservando también los tonos de superficie, borde, texto y semánticos del spec original):

| Grupo | Token Primitivo sugerido (por valor medido) | Hex | Uso / Origen Spotify |
|-------|----------------------------------------------|-----|----------------------|
| **Marca** | `spotifyGreen64` / `emerald64` | `#1ED760` | Verde Spotify principal (Play, activo, CTA) |
| | `spotifyGreen52` / `emerald52` | `#1DB954` | Variante pressed / borde verde |
| | `emeraldDark42` (Light AA) | `#128A3D` | Variante verde con contraste AA sobre claro (`light.accentInk`) |
| | `emerald06` | `#04140B` | Tinta oscura sobre relleno verde (`onAccent`) |
| **Neutros Dark** | `neutral07` | `#121212` | Near Black — Fondo base de `Scaffold` (`background`) |
| | `neutral09` | `#181818` | Dark Surface — Superficie de tarjetas/contenedores (`surface`) |
| | `neutral12` | `#1F1F1F` | Mid Dark — Superficie interactiva alternativa / inputs (`surfaceAlt`) |
| | `neutral15` | `#252525` | Dark Card — Tarjetas elevadas |
| | `neutral16` | `#272727` | Mid Card — Superficie alternativa |
| | `neutral17` | `#282828` | Elevated Surface — Mini-Player, Bottom Sheets, chips inactivos (`surfaceElevated` / `surfaceHighest`) |
| | `neutral21` | `#333333` | Highlight / estado presionado táctil |
| | `neutral30` | `#4D4D4D` | Border Gray — Bordes discretos |
| | `neutral42` | `#6A6A6A` | Muted / placeholders |
| | `neutral49` | `#7C7C7C` | Light Border — Botones outlined ("Seguir", drag handle) |
| **Texto / Blanco** | `ink100` | `#FFFFFF` | White — Texto principal (`textPrimary`) |
| | `ink99` | `#FDFDFD` | Light — Máximo énfasis |
| | `ink80` | `#CBCBCB` | Near White — Texto secundario brillante |
| | `ink70` | `#B3B3B3` | Silver — Texto secundario, artistas, subtítulos (`textSecondary`) |
| | `neutral93` | `#EEEEEE` | Light Surface — Buscador estilo Spotify / botones claros |
| **Semánticos** | `red64` | `#F3727F` | Negative Red — Error (`error`) |
| | `orange68` | `#FFA42B` | Warning Orange — Advertencia (`warning`) |
| | `blue63` | `#539DF5` | Announcement Blue — Info (`info`) |
| **Sombra / Base** | `black` | `#000000` | Negro puro para sombras (`0.3` media / `0.5` pesada) y `onAccent` |

> **Nota sobre `lib/core/app_colors.dart` y `test/theme_test.dart`:**
> - En `lib/core/app_colors.dart`, alinear `kPrimaryGreen`, `kDarkBg` y `kSurfaceDark` con los nuevos valores de `LuminaPrimitives` (`#1ED760`, `#121212`, `#181818`) o eliminar usos residuales si ya no se consumen.
> - En `test/theme_test.dart`, actualmente existe un test que valida `const Color(0xFF2FD27A)`. Al migrar `LuminaPrimitives` a `#1ED760`, actualizar dicho test intencionalmente y añadir pruebas de contraste AA para `LuminaColors.dark` y `LuminaColors.light`.

### 2.2 Mapeo en `LuminaColors` (Tier 2 — Slots Semánticos)
Conservar la interfaz de `ThemeExtension<LuminaColors>` (`of(context)`, `copyWith`, `lerp`) actualizando `dark` y `light` (y añadiendo nuevos slots si se requieren, p. ej. `surfaceInteractive`, `warning`, `info`, `searchBarFill`, `searchBarText`):

- **`LuminaColors.dark`:**
  - `background`: `#121212`
  - `surface`: `#181818`
  - `surfaceElevated`: `#282828` (o `#1F1F1F` con borde/sombra según capa)
  - `surfaceHighest`: `#282828`
  - `hairline`: `#FFFFFF` al `8%` (`0x14FFFFFF`)
  - `accent`: `#1ED760`
  - `accentInk`: `#1ED760`
  - `onAccent`: `#000000`
  - `accentSoft`: `#1ED760` al `12%`
  - `accentGlow`: `#1ED760` al `25%–30%` (discreto, sin halo neón exagerado)
  - `textPrimary`: `#FFFFFF`
  - `textSecondary`: `#B3B3B3`
  - `textTertiary`: `#6A6A6A` (mantener contraste legible en etiquetas no críticas, o `#8F8F8F` donde requiera AA)
  - `trackBase`: `#FFFFFF` al `24%` (pista inactiva del scrubber estilo Spotify)
  - `shadow`: `#000000` al `50%` (sombras pesadas `0x80000000` / `0x4D000000`)
  - `scrim`: `#121212` al `88%`
  - `backdropTop`: tono carbón-esmeralda muy sutil `#172B20` (o derivado oscuro de la carátula)
- **`LuminaColors.light`:**
  - Autorado a mano con `#F6F7F9` / `#FFFFFF` / `#EEEEEE`, `textPrimary: #121212`, `textSecondary: #535353` (para cumplir AA), `accent: #1ED760`, `accentInk: #128A3D` (para texto/íconos verdes legibles sobre fondo claro), `onAccent: #000000`.

### 2.3 `ColorScheme` en `lib/theme/lumina_theme.dart`
- Mantener `ColorScheme(...)` autorado a mano (**prohibido** `fromSeed` o `dynamic_color`).
- Desactivar `surfaceTintColor: Colors.transparent` en `ThemeData`, `AppBarTheme`, `CardThemeData`, `BottomSheetThemeData` y `DialogThemeData` para que Material 3 no tiña `#181818` / `#282828` con tinte tonal.
- Usar `error: LuminaPrimitives.red64` (`#F3727F`) en lugar de `#CF6679`.

---

## 3. Tipografía y Formas (`LuminaShapes` + `TextTheme`)

### 3.1 Tipografía Móvil
- **Fuentes:** Mantener fuentes locales / del sistema (`Roboto` en Android / fallback iOS, o fuentes geométricas empaquetadas en `assets/fonts/` si se agregan en `pubspec.yaml` + `LicenseRegistry`; **prohibido** `google_fonts` por HTTP en runtime).
- **Jerarquía de tamaños (a definir en `TextTheme` dentro de `lib/theme/lumina_theme.dart`, nunca con `fontSize` literal en pantallas):**
  - `headlineMedium` (Título de pantalla: *Librería*, *Favoritos*, *Listas*, *Ajustes*): `24`, `w700`, `letterSpacing: -0.5`
  - `titleLarge` (Cabecera de sección / título en *FullPlayer*): `20`–`22`, `w700`, `letterSpacing: -0.3`
  - `titleMedium` (Título de tarjeta / playlist): `15`–`16`, `w700`
  - `bodyLarge` (Título de canción en fila): `15`–`16`, `w500`–`w600`
  - `bodyMedium` (Subtítulo / artista): `13`, `w400`, `textSecondary` (`#B3B3B3`)
  - `labelLarge` (Chips y botones pill): `13`–`14`, `w700`
  - `labelSmall` (Nav bar labels, badges, contadores): `11`, `w500`–`w600` (y `FontFeature.tabularFigures()` en contadores de duración del reproductor).

### 3.2 `LuminaShapes` (`lib/theme/lumina_shapes.dart`)
Migrar los radios actuales (muy curvos) a la geometría compacta de Spotify Mobile:

| Slot en `LuminaShapes` | Valor Actual (Lumina) | Nuevo Valor Spotify | Uso |
|------------------------|-----------------------|---------------------|-----|
| `artworkLarge` | `28` | **`8`** | Carátula en `FullPlayerScreen` y cabecera de Playlist |
| `artworkMedium` | `22` | **`6`** | Portadas de listas/playlists en cuadrícula o carruseles |
| `artworkSmall` | `12` | **`4`** | Miniaturas `48x48` en filas y `40x40` en `LuminaMiniPlayer` |
| `card` | `18` | **`6`** | Tarjetas compactas / quick-tiles |
| `miniPlayer` | `20` | **`8`** | Cápsula flotante de `LuminaMiniPlayer` |
| `sheet` | `30` | **`16`** | Esquinas superiores de Bottom Sheets y `FullPlayerScreen` |
| `field` | `16` | **`6`–`8`** (o `pill: 9999`) | Barra de búsqueda (en Spotify Mobile: `6`–`8` para el buscador blanco o `9999` para pills) |
| *(Nuevo slot)* `pill` | — | **`9999`** | Chips de filtro, botones CTA y pill buttons |
| *(Nuevo slot)* `badge` | — | **`2`** | Etiquetas pequeñas (`MP3`, `FLAC`, `E`) |

---

## 4. Plan de Migración por Pantalla y Widget Real de `lumina_player`

### 4.1 Shell Principal y Bottom Navigation (`lib/screens/music_library_page.dart`)
`lumina_player` cuenta actualmente con 4 pestañas (`Librería`, `Favoritos`, `Listas`, `Ajustes`) en un `FadeIndexedStack`:
- **Barra de navegación inferior estilo Spotify:**
  - Envoltorio con degradado vertical oscuro sobre el contenido (`Colors.transparent` → `colors.background` al 92% → `colors.background` sólido) para que las listas fluyan suavemente por debajo sin corte abrupto.
  - Ítems activos en `#FFFFFF` (`textPrimary`) con ícono relleno y etiqueta `w600`; inactivos en `#B3B3B3` (`textSecondary`) con ícono de contorno y etiqueta `w400` (en Spotify Mobile la pestaña activa es blanca, no verde).
  - Respetar el *bottom clearance* en las listas de las 4 pestañas para que el Mini-Player flotante nunca oculte la última canción o tarjeta.

### 4.2 Mini-Player Flotante (`lib/widgets/lumina_mini_player.dart`)
- **Forma y superficie:** Radio `shapes.miniPlayer` (`8`), margen horizontal estrecho (`8dp`), altura compacta (`~58dp`). Fondo `#282828` (o tinte oscuro derivado de la carátula mezclada con `#181818`) con sombra `colors.shadow`, sin borde brillante grueso.
- **Contenido:** Carátula `40x40` con radio `shapes.artworkSmall` (`4`), título `13–14px w600` (`#FFFFFF`), artista `12px w400` (`#B3B3B3`), botón Favorito/Siguiente discreto y Play/Pause (`24dp` con área táctil `48x48`).
- **Barra de progreso integrada:** Línea fina de `2dp` pegada al borde inferior interno (track `colors.trackBase`, progreso `#FFFFFF`). Mantener `RepaintBoundary` y `StreamBuilder` aislado para cero lag.
- **Gestos:** Tap abre `FullPlayerScreen`; swipe horizontal (`DismissDirection` o `GestureDetector` horizontal) para pasar a pista siguiente/anterior.

### 4.3 Reproductor Completo (`lib/screens/full_player_screen.dart` + `lib/widgets/player_background.dart`)
- **Fondo (`PlayerBackground`):** Gradiente vertical suave desde color oscuro dominante de la carátula (o `backdropTop`) hacia `#121212` (`colors.background`). Conservar la arquitectura sin `BackdropFilter` costoso.
- **Cabecera superior:** Botón colapsar (`keyboard_arrow_down`), contexto centrado en 2 líneas (`REPRODUCIENDO DESDE` en `10px w700` uppercase con tracking + nombre de librería/playlist en `12px w700`), y menú `more_vert` (para acceder a Ecualizador, Crossfade, Temporizador, Cola).
- **Carátula:** Cuadrada (`AspectRatio(1)`), radio `shapes.artworkLarge` (`8`), sombra pesada (`blurRadius: 24, offset: Offset(0, 12)`).
- **Info + Like:** Título (`22px w700`, `#FFFFFF`) y artista (`15px w400`, `#B3B3B3`) a la izquierda; botón Favorito (`#1ED760` relleno cuando es favorita) a la derecha.
- **Barra de progreso:** Track fino (`3dp`–`3.5dp`), activo `#FFFFFF`, inactivo `colors.trackBase`, thumb circular pequeño (`6dp` de radio) y tiempos abajo con `FontFeature.tabularFigures()`. **Mantener el scrubber aislado** en su propio `StreamBuilder` + `RepaintBoundary` (prohibido `setState()` global).
- **Controles principales (fila de 5):**
  - Shuffle (`22dp`, `#1ED760` + punto indicador `4dp` debajo cuando activo).
  - Anterior (`34dp`, `#FFFFFF`).
  - **Botón Play/Pause central:** Círculo **blanco `#FFFFFF`** (`64dp`) con ícono **negro `#000000`** (`32dp`) — firma visual del reproductor de Spotify Mobile.
  - Siguiente (`34dp`, `#FFFFFF`).
  - Repeat (`22dp`, `#1ED760` + punto indicador `4dp` debajo cuando activo).
- **Fila inferior:** Ecualizador / Crossfade / Timer a la izquierda, Cola de reproducción (`QueueBottomSheet`) a la derecha.

### 4.4 Pestaña *Librería* (`music_library_page.dart`)
- **Cabecera limpia estilo Spotify:** Título `"Tu biblioteca"` / `"Librería"` (`24px w700`), acciones rápidas arriba (búsqueda, orden/filtro, botón `+` o acceso a *Recientes* / *Aleatorio*).
- **Barra de búsqueda estilo Spotify:** Contenedor pill/rounded (`shapes.field` o `shapes.pill`), en reposo `#1F1F1F` (o estilo barra blanca `#EEEEEE`/`#FFFFFF` con texto `#121212` en vista de búsqueda dedicada), ícono de lupa y botón de limpiar `X`.
- **Chips de filtro horizontales:** Cápsulas (`shapes.pill` `9999`) para *Todas*, *Carpetas*, *Recientes*, *Por artista*, etc.:
  - Inactivo: fondo `#282828`, texto `#FFFFFF`.
  - Activo: fondo `#1ED760`, texto `#000000` (`w600`).
- **Quick-Access Grid opcional arriba (2 columnas × 2–3 filas):** Playlists o canciones recientes en mini-tarjetas horizontales compactas (`height: 56dp`, radio `shapes.artworkSmall` `4`, fondo `#282828`, miniatura `56x56` pegada a la izquierda + título `13px w700`).
- **Filas de canciones (*Track Row*):**
  - Sin tarjetas envolventes ni bordes por fila; separación compacta (`padding vertical: 6dp, horizontal: 16dp`).
  - Carátula `48x48` con radio `shapes.artworkSmall` (`4`).
  - Título `15px w500–w600`: **en `#1ED760` cuando es la canción actual en reproducción**, `#FFFFFF` en el resto. (Acompañado de ícono/indicador de reproducción para no depender solo del color — regla `accessibility-as-code`).
  - Subtítulo `13px w400` en `#B3B3B3` (artista + badge opcional de formato `shapes.badge`).
  - Botón `more_vert` a la derecha (`48x48` hit target).

### 4.5 Pestañas *Favoritos* y *Listas* (`music_library_page.dart`, `create_playlist_screen.dart`, `add_songs_screen.dart`)
- **Pestaña *Favoritos*:** Cabecera estilo playlist *"Tus me gusta"* con gradiente suave oscuro (violeta/carbón o acento oscuro → `#121212`), contador de canciones en `#B3B3B3`, botón Shuffle + **botón Play circular verde `#1ED760` (`52dp`–`56dp`)** con ícono `#000000`, y lista de *Track Rows*.
- **Pestaña *Listas*:** Vista lista/grid estilo Spotify Library (`64x64` carátula con `shapes.artworkSmall` `4` o `6`, título `15px w600`, subtítulo `"Playlist • X canciones"` en `#B3B3B3`) + botón `"Nueva playlist"` estilo pill.
- **Vista de detalle de Playlist:** `CustomScrollView` con `SliverAppBar(pinned: true)`, portada centrada (`~220dp`, `shapes.artworkLarge` `8`, sombra pesada), título `22–24px w700`, acciones (añadir canciones, editar, eliminar) + **botón Play circular `#1ED760` (`56dp`)** a la derecha.

### 4.6 Pestaña *Ajustes* y Hojas Modales (`queue_bottom_sheet.dart`, `equalizer_sheet.dart`, `crossfade_settings_sheet.dart`, `library_filter_sheets.dart`, `dialogo_actualizacion.dart`)
- **Ajustes:** Listas limpias estilo Spotify Settings sobre `#121212` con encabezados de grupo `14px w700` en `#FFFFFF`, filas con título `15px w500` y descripción `13px` en `#B3B3B3`, switches con `activeTrackColor: #1ED760`, divisores sutiles `colors.hairline`.
- **Bottom Sheets (Cola, Ecualizador, Crossfade, Filtros, Menú de canción):**
  - Fondo `#282828` (`surfaceHighest` / `surfaceElevated`), `BorderRadius.vertical(top: Radius.circular(shapes.sheet))` (`16`).
  - *Drag handle* superior centrado (`36x4dp` en `#7C7C7C`, radio `9999`).
  - Cabecera compacta (con carátula `48x48` si es menú de canción) y filas de acción `height: 52dp` con ícono `#B3B3B3` y texto `#FFFFFF`.

---

## 5. Movimiento, Háptica y Rendimiento

- **Tokens obligatorios (`LuminaMotion` / `LuminaHaptics`):**
  - Nunca escribir `Duration(milliseconds: ...)` ni `Curves.*` fuera de `lib/theme/lumina_motion.dart`.
  - Siempre envolver duraciones con `LuminaMotion.resolve(context, motion.short)` para respetar *Reduced Motion* (`MediaQuery.disableAnimationsOf(context)` → `Duration.zero`).
  - Usar `LuminaHaptics.fire(context, HapticEvent.commit | select | success | reject)` en acciones clave.
- **Microinteracción *Press-Scale*:** Escala sutil (`0.96`) con `motion.short` (`120ms`) y `motion.press` al presionar botones Play, chips y tarjetas destacadas.
- **Rendimiento 60/120 FPS:**
  - Usar `ListView.builder` / `Slivers` en todas las listas.
  - Conservar `CachedArtwork` con `size` / `cacheWidth` / `cacheHeight` acotados.
  - Usar `const` en subárboles estáticos y `RepaintBoundary` en elementos animados/frecuentes.

---

## 6. Fases de Migración Recomendadas para el Agente

Ejecutar en orden incremental verificando `flutter analyze` y `flutter test` tras cada fase:

1. **Fase 1 — Sistema de Diseño (`lib/theme/` + `test/theme_test.dart`):**
   - Actualizar `LuminaPrimitives`, `LuminaColors` (`dark` y `light`), `LuminaShapes` (añadiendo `pill` y `badge`, ajustando radios a `4/6/8/16`), `LuminaTheme` (`surfaceTintColor: Colors.transparent`, `TextTheme` compacto, `error: red64`), `lib/core/app_colors.dart` y `test/theme_test.dart`.
2. **Fase 2 — Shell, Bottom Navigation y `LuminaMiniPlayer`:**
   - Migrar la barra inferior al estilo Spotify (activo blanco, degradado oscuro) y `LuminaMiniPlayer` (radio `8`, superficie `#282828` / color de carátula, barra inferior `2dp`, swipe de pistas).
3. **Fase 3 — `FullPlayerScreen` y `PlayerBackground`:**
   - Migrar a gradiente dinámico sobre `#121212`, carátula cuadrada radio `8` con sombra pesada, seekbar fino blanco, botón Play central blanco `64dp`, y puntos indicadores verdes bajo Shuffle/Repeat.
4. **Fase 4 — *Librería* (`music_library_page.dart`):**
   - Migrar cabecera, buscador, chips cápsula (`#1ED760` activo / `#282828` inactivo), *Track Rows* compactas con título verde en pista activa y *bottom clearance*.
5. **Fase 5 — *Favoritos* y *Listas* (`music_library_page.dart`, `create_playlist_screen.dart`, `add_songs_screen.dart`):**
   - Migrar cabecera *"Tus me gusta"*, detalle de playlist con `SliverAppBar` + botón Play circular verde `56dp`, y vistas de creación/edición.
6. **Fase 6 — *Ajustes*, Modales y Pulido Final:**
   - Migrar `QueueBottomSheet`, `EqualizerSheet`, `CrossfadeSettingsSheet`, `LibraryFilterSheets`, `DialogoActualizacion`, `SplashScreen` y sección de Ajustes.
   - Ejecutar `flutter analyze`, `flutter test` y validar ausencia de valores estéticos crudos fuera de `lib/theme/`.
