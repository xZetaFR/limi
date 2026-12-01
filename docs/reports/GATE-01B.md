# Rapport Gate 01B — Fidélité visuelle de la Salle 01
Branche `feat/gate-01b-visual-fidelity` (depuis `32a343c`) · 2026-11-30 · Claude Code via Roblox Studio MCP et Blender MCP.
Statut : **livré pour revue, non validé**. Référence : [REF-01](../../art/references/REF-01.png), désormais officielle.

## Résultat
![REF-01 / Studio](../../art/captures/gate-01b/compare/REF-01_vs_Cam_REF01B.png)
À gauche REF-01, à droite la capture Studio `Cam_REF01B` (point d'apparition, hauteur d'œil mesurée 4,25).

La salle n'a plus rien d'un hall industriel :
- nef voûtée en berceau, rythmée par deux arcs doubleaux ;
- grandes baies cintrées à petits bois à gauche, posées sur un soubassement de mosaïque bas ;
- alcôve cintrée profonde à droite, où la passerelle ouverte est surélevée ;
- fosse minérale avec une bande de mosaïque en rive ;
- porte de sortie simple, encadrée de deux tirages photographiques originaux.

La lumière est chaude : le soleil de matin projette la grille des fenêtres au sol et sur la paroi de la fosse.

Écarts restants avec REF-01, par ordre d'importance :
1. **Vue depuis l'entrée moins profonde.** REF-01 montre les rives latérales, la fosse en perspective et la porte au loin. Ici, la fosse occupe toute la largeur, donc la vue est plus frontale et symétrique.
2. **Taches de soleil plus petites, moins de lumière au sol au premier plan.** C'est une limite d'éclairage direct sans GI : Roblox ne calcule pas le rebond chaud qui éclaire tout REF-01.
3. **Arêtes encore vives.** Aucun mesh adouci n'a été produit (voir « Restes »).
4. **Pas de plante.** Une plante en primitives aurait été pauvre ; il faudrait un mesh dédié.

## 1. Référence
- `art/references/REF-01.png` : copie byte à byte, SHA-256 `b8276925…62c8408d89`.
- ART-DIRECTION.md : REF-01 déclarée approuvée, avec la liste de ce qu'elle fixe pour les salles suivantes.
- ROOM-01.md : implantation Gate 01B en vigueur.
- STATUS.md à jour.

## 2. Éclairage
Réglages vérifiés et appliqués par le générateur :
- `LightingStyle = Realistic` (la place était en **Soft**) ;
- `PrioritizeLightingQuality = true` ;
- `GlobalShadows = true`.

`settings().Rendering.QualityLevel` a été passé à 21 par script. Pour les captures de référence, vérifier aussi à la main : **Studio > File > Studio Settings > Rendering > Editor Quality Level = Level 21** (et Graphics Mode Automatic).

Banc d'essai, avec la même caméra pour chaque configuration :

| Configuration | Résultat |
|---|---|
| soleil devant-gauche, 3 positions (`Frontal`) | les taches tombent derrière la caméra et le mur de sortie est à contre-jour : salle sombre |
| fill du ciel fort (EnvironmentDiffuse 0,9–1) | la pierre beige vire au gris-lavande |
| sans brume / sans Atmosphere / style Soft | aucune différence notable, ce n'était pas la cause |
| **soleil à gauche, légèrement en arrière, ~27°, ciel atténué, ambiance chaude (`Matin`, retenu)** | grille projetée au sol et sur la paroi de la fosse, plâtre beige chaud |
| `Lateral` (soleil plein côté) | larges taches au premier plan, moins de dessin sur la fosse |

Pas de saturation ni de bloom ajoutés : étalonnage neutre (contraste +0,04), bloom au seuil 2.

## 3. Architecture
- **Poutres → voûte et arcs.** Les poutres répétitives sont remplacées par une voûte en berceau (rayon 24) et deux arcs doubleaux de 40 d'ouverture. Ce sont de nouveaux modules du kit, `Vault` et l'`Arch` existant.
- **Baies monumentales.** Quatre baies cintrées de 7 × 15 à gauche, avec une vraie menuiserie à petits bois (5 × 11) et du verre. Allège à 1,6 seulement, sur un soubassement de mosaïque.
- **Sortie.** L'arc doubleau du fond cadre la porte (6 × 8,5, chambranle en pierre), et le couloir est éclairé en chaud.
- **Moins de répétition.** Les 10 niches ont disparu. Restent 3 tirages originaux, rendus en noir et blanc dans Blender : arcades, sphère, escalier.
- **Détails.** Banc minéral, tuyauterie technique dans la fosse et l'alcôve, deux appliques chaudes dans l'alcôve, cour extérieure en arcades visible par les baies. Pas de plante.

## 4. Passerelle et fosse
- **Vitrage supprimé.** La passerelle est ouverte, en métal brossé, avec un garde-corps côté nef et des consoles côté mur. Elle se trouve dans l'alcôve cintrée (ouverture 20, naissance à 7).
- **Cotes préservées.** Longueur 20, largeur 5, tag `Photographable`, attributs `SpanRequired = 16` et `OverlapPerSide = 2`.
- **Inaccessibilité.**
  - Le tablier est à Y 5 et la main courante à 8,2, alors que les pieds d'un saut par défaut montent à environ 6,4.
  - La passerelle est à au moins 7,5 studs de la rive, et ses abouts butent contre les murs de l'alcôve.
  - Le fond de l'alcôve est au niveau de la fosse et communique avec elle : on en remonte par l'escalier de service.
- **Garde-corps de rive supprimés** (aucun sur REF-01) : la fosse se récupère sans mourir.
- **Fosse minérale.** Parois et fond en béton, contreforts sans aucune prise, mosaïque sauge seulement en tête de paroi et en rive. Le turquoise saturé a disparu.
- **Écart assumé : pas de rives latérales.** Elles auraient permis de contourner l'énigme ; la fosse occupe donc toute la largeur (voir le premier écart).

## 5. Matériaux (Blender MCP)
`tools/materials/limi_materials.py` est exécuté dans Blender 5.3. Il produit des textures PBR originales, raccordables et déterministes (bruit FFT, graines fixes) :
- couleur / normale (OpenGL) / rugosité, plus la métallicité pour le métal ;
- sources dans `art/materials/textures/` et `art/materials/LIMI_materials.blend` (matériaux Principled d'aperçu).

Les textures sont téléversées sur Roblox ; leurs ids sont dans `art/roblox_assets.json` et `MaterialLibrary.lua`, qui crée cinq **MaterialVariant** partagés :

| Variant | Base | Échelle |
|---|---|---|
| LIMI_Plaster | Plaster | 12 studs |
| LIMI_Stone | Limestone | 8 studs, plus une variation de teinte déterministe par dalle |
| LIMI_TileWater | CeramicTiles | 4 studs, mosaïque de 0,5 stud, émail satiné (v2, moins brillant) |
| LIMI_Concrete | Concrete | 16 studs |
| LIMI_MetalBrushed | Metal | 4 studs |

Aucun mesh ni SurfaceAppearance : les primitives et le CSG (voûte, arcs, murs percés) ont suffi.

Vue rapprochée : `art/captures/gate-01b/Cam_Materials.png` et la capture Play `play/play_t1s.png`.

## 6. Composition FPS
- Le point d'apparition passe de Z 3,5 à **Z 10**, à 9 studs de la rive comme sur REF-01.
- Un script client minimal (`src/LIMIClient/SpawnView.client.lua`) aligne le regard sur le spawn. Sans lui, la caméra Play héritait de la caméra d'édition.
- Nouveau marqueur `Cam_REF01B`.
- Les marqueurs Gate 01 sont conservés à l'identique dans `Markers/Legacy`. Avant/après côte à côte dans `art/captures/gate-01b/compare/` ; `Cam_Reverse` n'a pas été recapturé, car il tombe hors de la nouvelle salle (plus courte).

## 7. Validation technique
Le générateur reste déterministe et idempotent, et le kit est conservé. Modules ajoutés : `ArchedWall`, `Vault`, `WindowGrid`, `Bench`, `Pipe`, `WallLamp`, `PhotoPrint`, `OpenCatwalk`, plus `jitter` sur `Floor`. Le build complet prend 0,2 s : 291 parts et 6 unions.

| Test (Play Studio) | Résultat |
|---|---|
| Déplacement et sauts au clavier | **validé à la main par l'utilisateur** (« déplacements, saut… ça fonctionne ») |
| 3 poses de la passerelle (clone à X −5 / 0 / +5, Y 0) puis navigation vers la plateforme de sortie | 3/3 atteintes (`playtest.json`) |
| Route vers le couloir de sortie | échec avec la porte de 5 (pathfinding) ; route trouvée après passage de la porte à 6 |
| Remontée de fosse / d'alcôve (2026-12-01) | **OK** : depuis le fond de la fosse et depuis le fond de l'alcôve (sous la passerelle), le personnage remonte par l'escalier de service jusqu'à la plateforme d'entrée (Y 3). Depuis l'alcôve, la navigation a dû être relancée deux fois (trajet long, limite de l'outil) ; la route est continue |
| Performances | 59,9 FPS en moyenne (plafond vsync), pire image 19 ms ; 309 parts, 6 unions, 665 instances dans le Workspace ; mémoire Studio totale 2 068 Mo |

Conditions des mesures : Play solo dans Studio, cette machine Windows 11, viewport 1391×628, qualité 21, LightingStyle Realistic, mesure client sur 6 s au point d'apparition.

La suite automatisée (`tools/playtest_room01.py`) est versionnée. Ses tests clavier ont d'abord échoué : il manquait `datamodel_type` dans l'appel MCP. La version corrigée n'a pas été relancée jusqu'au bout, car la vérification manuelle de l'utilisateur couvre ce point.

## Restes et recommandations
1. **Le seul écart de composition majeur est un choix de gameplay** : sans rives latérales, la vue reste plus frontale que REF-01. Deux options à trancher :
   - (a) rives latérales décoratives, séparées de la sortie par une coupure de plus de 10 studs ;
   - (b) accepter l'écart.
2. **Meshes adoucis (Blender)** : chanfreins des arcs, piles et nez de dalle, puis une plante. Ce sont les seuls meshes qui restent justifiés.
3. **Lumière** : tester une petite SurfaceLight chaude dissimulée pour simuler le rebond au sol, à n'essayer que si la direction le souhaite.
4. Gate 02 ne démarre pas sans accord.

## Problèmes rencontrés
- Dans Blender, changer l'espace colorimétrique d'une image après avoir écrit ses pixels la vide. Corrigé dans le script.
- Les noms de nœuds Blender sont localisés : recherche par type.
- Les raycasts touchaient la boîte de collision de la voûte : elle est désormais `CanQuery = false`.
- `user_keyboard_input` exige `datamodel_type` : sans lui, les touches étaient rejetées en silence.
- La caméra Play héritait de l'orientation de la caméra d'édition (voir § 6).
