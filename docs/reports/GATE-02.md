# Rapport Gate 02 — Système photographique instantané (démonstrateur)
Branche `feat/gate-02-photo-system` (depuis `d904753`). 2026-12-02. Claude Code via Roblox Studio MCP et Blender MCP.
Statut : **livré pour revue, non validé**. Gate 03 non commencée, rien fusionné dans main.

## En bref
Les trois comportements fonctionnent **réellement en Play**, avec de vraies captures CaptureService :
1. **Fragment** : on photographie l'escalier de l'alcôve, on le pose librement, il se matérialise avec ses collisions, et on traverse la fosse à pied. L'escalier source reste en place.
2. **Ordinaire** : une porte ou un mur photographiés donnent un tirage vertical à taille humaine, qui affiche l'image prise et reste un mur infranchissable.
3. **Portail** : le tableau gauche, cadré correctement, donne un tirage dont l'ouverture se traverse à pied. On arrive dans la vraie cour, dont le tableau montre la vue. Sans touche dédiée ni écran de chargement.

Vidéo réelle de la démo (Play, 50 s, 3 segments) : [art/captures/gate-02/demo_parcours.mp4](../../art/captures/gate-02/demo_parcours.mp4). Planche : [planche_demo.png](../../art/captures/gate-02/planche_demo.png).

## Phase A — Faisabilité de CaptureService
Preuve : [phaseA/](../../art/captures/gate-02/phaseA/) (vidéo et image).
- **Ça marche** : `CaptureService:CaptureScreenshot` en Play Studio renvoie un `rbxtemp://N` en 0,35 à 0,53 s. 4 prises de suite ont réussi.
- **L'image s'affiche partout** : ImageLabel à l'écran, SurfaceGui sur un objet tenu, SurfaceGui sur un objet posé dans le monde. Statut de chargement `Success`.
- **Constat clé** : la PlayerGui apparaît dans la capture. Le système masque donc son UI et le viewmodel pendant la prise, puis les restaure toujours, même en cas d'échec (testé).
- **Recadrage** : la résolution en pixels de la capture n'est pas exposée. On recadre donc la zone photo par mise à l'échelle dans un Frame `ClipsDescendants`, sans dépendre des pixels.
- **Pas de faux-semblant** : aucune image prédéfinie ne remplace une prise. Le seul visuel préparé est la peinture du tableau, qui est un décor ; la photo de ce tableau, elle, est prise en direct.
- **Limites** : l'image est temporaire et locale au client. Elle n'est ni téléversée ni conservée d'une session à l'autre, et n'est pas visible par les autres joueurs. Je n'ai pas testé dans une expérience publiée privée ; Play Studio a suffi.

## Architecture du produit (indépendante de la galerie)
```
ReplicatedStorage/PhotoSystem/          (src/PhotoSystem)
  Config          valeurs par défaut + Config.build(surcharges)
  Classifier      classification par contenu visible (client ET serveur)
  Shared          géométrie des tirages posés (cadre, ouverture, ancrage au sol)
  Client/Controller   machine d'états, entrées, UI minimale, sons
  Client/Capture      CaptureService + masquage/restauration
  Client/Viewmodel    appareil + bras, poses à ressorts
  Client/PrintVisual  affichage recadré de la vraie capture, développement
  Client/Placement    aperçu, rotation, distance, validation locale
  Client/PortalClient traversée du plan de la photo
  Server/PhotoServer  re-classification, validation, construction, plafond, reset
  Assets/             InstantCamera, ArmR, ArmL (gabarits normalisés)
ReplicatedStorage/PhotoDemo/DemoConfig  + ServerScriptService/PhotoDemo + StarterPlayerScripts/PhotoDemo
```
- **Le cœur ne connaît aucune salle** : il ne se base que sur des tags et des attributs.
  - `Photographable` sur un Model, avec l'attribut `FragmentId`.
  - `PhotoPortalTarget` sur une BasePart dont l'image est sur la face avant, avec l'attribut `DestinationId`.
  - `PhotoDestinationArrival` sur une BasePart qui donne la pose d'arrivée, avec `DestinationId`.
- **La démo n'apporte que la configuration**, plus les tags posés sur sa galerie et sa cour.
- **Pour un acheteur** : taguer ses objets, tableaux et points d'arrivée, puis appeler `PhotoServer.Start(cfg)` et `Controller.Start(overrides)`.

## Fonctionnement
- **États** : Prêt → Visée (clic droit maintenu, viseur à coins) → Capture (clic gauche, déclencheur, flash discret après la prise) → Éjection (papier vierge qui sort de la fente) → En main (développement en 2,6 s) → Aperçu (E) → Pose (E ou clic gauche) → Prêt.
- **Touches** : `Q` annule l'étape en cours ou range le cliché ; `R` pivote par crans de 15° ; la molette règle la distance d'un fragment ; Retour arrière fait le reset de la démo. Une seule photo en main à la fois.
- **Classification** (`Classifier.lua`) :
  - On échantillonne des points sur chaque cible taguée, on les projette dans la zone photo carrée (62 % de la hauteur d'écran) avec la vraie pose, le vrai FOV et le vrai ratio, puis on teste l'occultation par raycast.
  - **Portail** : au moins 92 % des points visibles dans la zone, et le cadre occupe au moins 30 % de la zone.
  - **Fragment** : au moins 75 % visibles, et une hauteur d'au moins 12 % de la zone.
  - **Priorité** : Portail, puis Fragment, puis Ordinaire.
  - **Côté serveur** : il re-classe lui-même à partir de la pose caméra déclarée, qui doit être à moins de 6 studs de la tête.
- **Fragment** : le modèle source est cloné et placé dans le « repère photo », en gardant sa distance et son lacet relatifs à la caméra.
  - Il descend jusqu'à reposer sur un appui à **chaque** extrémité.
  - Les collisions sont testées sur la géométrie réelle (`GetPartsInPart`), côté client et côté serveur.
  - La copie posée n'est plus une source photographiable.
- **Tirages posés** : le serveur construit la géométrie (marges papier solides).
  - Ordinaire : une plaque pleine.
  - Portail : quatre bandes solides autour d'une ouverture, qui correspond au rectangle du tableau dans la photo. L'échelle donne une ouverture d'une hauteur constante de 6,6 studs.
  - Le bas de l'ouverture repose au sol, le reste du papier s'enfonce dessous (tirage « planté »).
  - Le client y affiche sa capture recadrée.
- **Traversée** : le client, propriétaire réseau de son personnage, détecte le passage de l'avant vers l'arrière du plan, à l'intérieur de l'ouverture.
  - Il pivote le personnage vers la pose `Arrival`, en gardant l'orientation, la vitesse et la caméra relatives.
  - Le passage est à sens unique, avec 1,5 s de délai anti-reboucle.
  - L'ouverture affiche l'image capturée du tableau, c'est-à-dire la vue réelle de la destination depuis le point d'arrivée. Ce n'est **pas** un portail optique temps réel.

## Tests réels en Play
Résultats : [play/playtest.json](../../art/captures/gate-02/play/playtest.json), outil `tools/playtest_photo.py`.

**Méthode de test** :
- Les prises, aperçus et poses passent par les mêmes gestionnaires que les touches, via une API locale de test (`PhotoDemoAPI`), et non par de vrais clics de souris.
- Les déplacements utilisent la vraie touche W.
- Le harnais place le joueur et oriente sa caméra par script pour cadrer.

| Test | Résultat |
|---|---|
| Escalier photographié depuis 2 positions | Fragment, 86 % visible dans les deux cas |
| Escalier posé à 2 endroits, traversé à pied | pose 1 à X 0 / Z 28 : on traverse jusqu'au couloir (Z 57) ; pose 2 à X 5 / Z 31 : on arrive sur la plateforme de sortie |
| Escalier en porte-à-faux (une seule rive) | refusé (« appuis 1 ») ; la pose n'a pas lieu |
| Photo de la porte d'entrée, puis d'un mur | Ordinaire ; tirage posé ; le joueur est bloqué devant (Z 7,4, tirage à 6,7) |
| Tableau gauche bien cadré (8,5 studs) | Portail : 100 % visible, remplissage ≥ 0,30 |
| Tableau partiellement hors cadre | Ordinaire, pas de portail |
| Tableau trop loin (10,5 studs, remplissage ≈ 0,27) | Ordinaire. Constaté pendant l'enregistrement : la photo montre le tableau mais reste un mur |
| Tirage-portail posé à 2 endroits, traversé | arrivée dans la cour les deux fois (monde Z ≈ 632, cour à 600) |
| Annulations | visée → Prêt ; aperçu → En main ; en main → rangé |
| Échec de capture (chemin d'erreur forcé) | retour à Prêt, UI restaurée (`true`) |
| Rejet serveur d'un identifiant de prise inconnu | `false capture` |
| 10 cycles prise → pose → reset | 708 → 708 instances ; 0 objet posé restant |

**Mesures** (Play solo Studio, cette machine, viewport 1197 × 628) :
- Prise : 349 à 534 ms (délai du rappel CaptureService).
- Pose (aller-retour serveur) : 64 à 67 ms.
- Image : **59,8 FPS** en moyenne (plafond de l'écran), pire image 18 à 19 ms, avec la fenêtre Studio au premier plan. Studio plafonne à 14,9 FPS quand il est en arrière-plan.
- Plafond : 6 objets posés ; au-delà, le plus ancien est retiré.

## Appareil, viewmodel, sons
- **Appareil** (`tools/meshes/limi_camera.py`, Blender) : boîtier ivoire mat aux arêtes adoucies, façade graphite, objectif noir avec bague et verre, déclencheur terre cuite, viseur, fenêtre de flash, fente d'éjection. Pas de logo. Échelle réelle de 15 cm (0,54 stud).
- **Animations** : poses à ressorts (sortie, visée, déclenchement avec bouton enfoncé, éjection du papier par la fente, prise en main gauche, aperçu, rangement), plus un léger balancement à la souris et à la marche.
- **Sons** : 6 sons originaux synthétisés (`tools/audio/limi_sounds.py`, `art/audio/`) : déclencheur, moteur d'éjection, papier, pose, froissement, portail. **Pas encore dans la démo** : le dossier `art/audio` n'est pas autorisé au téléversement dans les permissions MCP. Le code les branche dès que leurs ids sont dans `DemoConfig.Sounds`.

## Destination
`Courtyard01` (`src/LIMIBuild/Courtyard01.lua`), construite à 600 studs de la galerie :
- pelouse, chemin de dalles, grande arche isolée ivoire, murs bas, deux blocs, ciel ouvert, ombres longues ;
- l'image du tableau gauche est une vue rendue depuis le point d'arrivée (`art/prints/PRINT-04_courtyard.png`).

## Limites et points faibles (réels)
1. **Bras du viewmodel peu convaincants.** Le bras gauche qui tient le tirage passe ; le bras droit est surtout masqué. Il faudrait un vrai rig et une animation dédiée. C'est le principal point faible visuel.
2. **Pas de son dans la démo** tant que le dossier `art/audio` n'est pas autorisé.
3. **Portail non optique** : l'ouverture affiche l'image capturée (fixe), la traversée est un déplacement côté client, et elle est à sens unique.
4. **Fragments préconfigurés** : le modèle tagué est copié entier, pas découpé selon le cadre. Le lacet relatif à la prise est conservé : une photo prise de biais demande quelques crans de R pour aligner l'escalier.
5. **Captures locales** : rien n'est synchronisé entre joueurs, et le multijoueur n'est pas testé (prévu pour Gate 03).
6. **Vidéo et images** : l'enregistrement est limité à environ 30 s, d'où 3 segments joints. Le viewport fait 1197 × 628 ; aucun agrandissement artificiel.
7. **Assets permanents sur le compte** : 2 versions inutilisées (appareil v1 `74109266602725`, bras v1 `107141276617151`) remplacées par la v2.

## Reconstruction
1. `python tools/studio_mcp.py build` : synchronise `src/` (LIMIBuild, PhotoSystem, PhotoDemo) et reconstruit la galerie et la cour.
2. `python tools/studio_mcp.py luau tools/setup_photo_assets.lua` : normalise l'appareil et les bras depuis `ServerStorage/LIMIAssets` vers `PhotoSystem/Assets`.
3. Meshes : `tools/meshes/limi_camera.py` (Blender) génère les GLB ; ids dans `art/roblox_assets.json`.
4. Tests : `python tools/playtest_photo.py`. Vidéo : `python tools/record_demo.py`.

Place Roblox sauvegardée (cloud, place `99894366364368`).
