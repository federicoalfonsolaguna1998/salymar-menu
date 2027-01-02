# TUCHTA – Cartel de Chiapas

Juego 3D de mundo abierto para Android, con historia, ciudad y personajes ficticios inspirados en Tuxtla Gutiérrez. No usa contenido de GTA ni de otra franquicia.

- `game/`: proyecto completo de Godot 4.6.3 (código, modelos, texturas, sonidos).
- `tools/`: generadores en Python de ciudad, vehículos, personajes, audio, voces e icono.

## Instalar
1. Copia `TUCHTA_CARTEL_DE_CHIAPAS.apk` al teléfono y ábrelo.
2. Acepta «instalar apps de origen desconocido».

Requisitos: Android 7.0 o superior, procesador ARM de 64 bits, OpenGL ES 3.0. Funciona sin internet; el único permiso es vibrar.

## Qué incluye
| Área | Contenido |
|---|---|
| Ciudad | Cuadrícula de calles y avenidas con Parque de la Marimba, Av. Central, Catedral, Parque Central, Palacio, Plaza Kristal, Plaza Américas, mercado, gasolinera, taller, bodegas, colonias, cerros y Mirador |
| Tráfico | 24, 40 o 60 autos en circulación según calidad, más estacionados; 13 tipos de vehículo, semáforos, vueltas, claxon, choques, daño, fuego |
| Personaje | Caminar, correr, saltar, agacharse, rodar, saltar obstáculos, 7 atuendos, golpes y 5 armas |
| Coberturas | Detección automática en muros, bardas, autos y objetos; asomarse, disparar a ciegas, moverse pegado, rodear esquinas y correr a otra cobertura |
| IA | Patrulla, oye disparos, persigue, flanquea, se cubre, se retira y actúa en grupo |
| Policía | 5 estrellas, patrullas, bloqueos, helicóptero, arresto, zona de búsqueda |
| Cámaras | Primera y tercera persona, a pie y en vehículo, con interior |
| Historia | 12 misiones cortas con voces, que empiezan solas: ve al lugar marcado, elimina a los narcos y listo; modo libre con emboscadas; 4 trabajos repetibles; tiendas de ropa, armas, taller, clínica y casa |
| Ambiente | Ciclo día/noche, nubes, lluvia, charcos, truenos, alumbrado y faros |

## Materiales PBR
- Ciudad: 16 capas a 1024 px con color, normal y ORM (oclusión, rugosidad, metal), más desgaste y escurrimientos. Suelo: asfalto, pasto, tierra y roca igual.
- Personajes: color, normal y ORM por pieza. Autos: pintura metalizada con barniz.
- Mapas de Poly Haven (CC0); los de vidrios, puertas, aparadores y ropa se derivan del dibujo. Se regeneran con `tools/build_textures.py` y `tools/build_chars.py`.
- En calidad **Baja** la ciudad y los cerros omiten el mapa ORM y el terreno también el relieve, para teléfonos modestos.

## Cómo van las misiones
- Empiezas con pistola, subfusil, escopeta y chaleco. Los narcos atacan en cuanto empieza la primera misión.
- El recuadro de arriba dice el paso actual, a dónde ir y los metros que faltan. Luz amarilla: destino. Flechas rojas: enemigos.
- Si el lugar está lejos, aparece un auto azul cerca.
- Antes de cada misión se recargan balas, vida y chaleco. Si pierdes, reintentas cerca de donde caíste.
- **Pausa → Modo libre** para pasear; ahí mismo se retoma la historia.

## Controles
Palanca izquierda: moverse o girar el volante. Deslizar a la derecha: cámara. Botones: disparar, apuntar, cubrirse, saltar, agacharse, recargar, cambiar arma, subir/bajar y cámara. En vehículo: acelerar, frenar/reversa, freno de mano y claxon. Sensibilidad, tamaño de botones, calidad, resolución y FPS se cambian en **Ajustes**.

## Compilar
Dependencias: Godot 4.6.3 con plantillas de exportación, JDK 17 o 21, Android SDK (platform-tools, build-tools 35, platform 35), con sus rutas puestas en los ajustes del editor de Godot.

```bash
godot --headless --path game --import
KEYSTORE=/ruta/llave.keystore KEY_ALIAS=alias KEY_PASS=clave tools/build_apk.sh
```
El APK queda en `build/`. La llave de firma **no** está en el repositorio. Android solo actualiza una app si la nueva versión usa la misma llave; con otra hay que desinstalar antes, lo que borra la partida.

Los generadores de `tools/` solo hacen falta para rehacer los recursos: usan bpy, numpy, scipy, Pillow, trimesh, ffmpeg y kokoro-onnx, además de los paquetes originales citados abajo.

## Pruebas automáticas (`game/dev/`, no van en el APK)
```bash
godot --headless --path game --fixed-fps 60 --audio-driver Dummy res://dev/toques.tscn
MI=1,2,3,4 godot --headless --path game --fixed-fps 60 --audio-driver Dummy res://dev/bot.tscn -- misiones m_ 10
```
`toques` maneja el juego con eventos táctiles (23 comprobaciones). `misiones` recorre la lógica de las 12 misiones, `alcance` revisa que se pueda llegar a cada destino y `ritmo` mide cuánto tardan en atacarte. En `misiones` el robot se teletransporta y hace daño directo, así que **no mide la dificultad**.

## Limitaciones conocidas
- **Motor:** se pidió Unity. El entorno de desarrollo no tenía acceso a sus descargas ni a una licencia, así que se usó Godot con GDScript. No hay C#, URP ni IL2CPP.
- **Sin prueba en un teléfono real.** Se ejecutó el contenido del APK en PC con OpenGL ES por software. Los 30/60 FPS son objetivos de diseño, no mediciones en Android.
- El audio se generó y se carga, pero nadie lo ha escuchado para ajustar la mezcla.
- Los edificios no tienen interior; las tiendas se usan desde un marcador en la puerta.
- La ciudad es una versión compacta e inspirada, no un plano exacto de Tuxtla. Hay marcas y nombres ficticios.
- El daño visual de los vehículos se ve como pintura golpeada, humo y fuego; la carrocería no se deforma.
- Los reflejos son del cielo, no de los edificios (límite de rendimiento móvil).
- Las voces son sintéticas.
- Solo ARM de 64 bits.

## Licencias de terceros
Godot Engine y Jolt Physics (MIT) · MakeHuman/MPFB2 (CC0) · Universal Animation Library 1 y 2 de Quaternius (CC0) · Poly Haven (CC0) · Bebas Neue, Rubik, Lobster, Pacifico y Alfa Slab One (SIL OFL) · voces con Kokoro-82M (Apache-2.0). Lo demás se creó para este juego.
