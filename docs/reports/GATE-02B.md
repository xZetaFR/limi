# Rapport Gate 02B — Product Polish (système photographique)
Branche `feat/gate-02b-product-polish` (depuis `5980cf3`). 2026-12-02. Claude Code via Roblox Studio MCP et Blender MCP.
Statut : **livré pour revue, non validé**. Rien fusionné dans main. Gate 03 non commencée. La galerie n'a pas été refaite.

## En bref
- **Parcours complet joué uniquement avec les vraies entrées du joueur**, depuis le spawn, sans téléportation, sans PhotoDemoAPI et sans coupe dans l'action : [manual_run.mp4](../../art/captures/gate-02b/manual_run.mp4) (65 s, avec son) ; journal : [manual_run.json](../../art/captures/gate-02b/manual_run.json) ; planche : [planche_manual_run.png](../../art/captures/gate-02b/planche_manual_run.png) ; images : [stills/](../../art/captures/gate-02b/stills/).
- **Appareil v3** modélisé dans Blender et **mains articulées** : la main droite tient l'appareil, l'index sur le déclencheur ; la main gauche pince le tirage.
- **Six sons originaux** intégrés et synchronisés, tous modérés « Approved ».
- **Portail** : ouverture limitée à l'intérieur du tableau, plus de double cadre. Vue 3D en direct avec parallaxe. Cour retravaillée.
- **Intégrité serveur** : 15 attaques testées, toutes rejetées ([security.json](../../art/captures/gate-02b/security.json)).

## P1 — Appareil et mains
- **Appareil v3** (source : `tools/meshes/limi_camera.py`, import : `tools/setup_photo_assets.lua`). Il compte 15 pièces :
  - coque compacte biseautée (1,7 cm, 6 segments) avec un joint de coque ;
  - grip texturé ;
  - objectif avec verre ;
  - déclencheur avec bague ;
  - viseur arrière avec oculaire, et fenêtre de visée avant ;
  - flash, trappe et LED ;
  - molette et interrupteur ;
  - **fente d'éjection fonctionnelle** : le tirage sort par l'attachement `Slot`.

  Les couleurs sont ivoire et graphite. Taille dans Roblox : 0,48 × 0,36 × 0,45.
- **Avant / après** : [camera_v3_avant_arriere_blender.png](../../art/captures/gate-02b/camera_v3_avant_arriere_blender.png) (rendu Blender). Les poses en Play sont visibles dans [stills/](../../art/captures/gate-02b/stills/) et sur la planche : appareil de dos avec l'index sur le déclencheur, tirage tenu par la main gauche.
- **Mains** (`Client/HandRig.lua`) : main procédurale par cinématique directe. Elle se compose d'une manche, d'une paume, de 4 doigts à 3 segments et d'un pouce. Les pièces viennent du `LIMI_HandKit` (Blender).
  - Poses : Relaxed, Grip, GripPress (index enfoncé au déclenchement), Support, PinchOpen, Pinch.
  - Le point de pince est placé sur le papier (`_pinchAt`).
  - Les avant-bras partent du bas de l'écran ; la fin de manche n'est plus visible.
- **Limites** : la main est faite de primitives arrondies, pas d'un mesh skinné. Le pincement est vérifié visuellement, sans test de pénétration automatique.

## P2 — Sons, animations, UI
- **Sons** : téléversés après autorisation du dossier `art/audio`. Sources : `tools/audio/limi_sounds.py`. Ids dans `art/roblox_assets.json`.

  | Son | Déclenchement |
  |---|---|
  | Shutter | au clic |
  | Eject | pendant l'éjection |
  | Paper | à la sortie du papier (+0,8 s) |
  | Rustle | quand on lève ou range le tirage |
  | Place | à la matérialisation |
  | Portal | à la traversée |

  La vidéo a bien une piste audio (moyenne −33 dB, crête −5,6 dB).
- **Animations** : poses à ressorts continues. Le papier sort de la fente et la main gauche vient le pincer, puis il se révèle progressivement.
- **UI** : coins de viseur et une ligne d'aide (« Clic droit viser », etc.). Les toasts sont courts, par exemple « Ce cliché peut devenir une structure » ou « Ce cliché ouvre un passage ». **Plus aucun identifiant technique** à l'écran.

## P3 — Transition et ergonomie de pose
- **Matérialisation** (`Controller.materialize`, ≈ 1,15 s) : le papier vole de la main vers la cible en grandissant. Les pièces de la structure apparaissent en fondu, avec un contour lumineux bref.
- **Pose** :
  - aperçu dans le cadre de la photo ;
  - distance réglée à la molette (4 à 40 studs) ;
  - **R** tourne par crans de 15° ;
  - **aimantation facultative** aux axes, dans ±20° ; on peut poser hors axe.
  - L'aperçu passe au rouge et donne la raison si la pose est invalide (`appuis`, `collision`, `joueur`).
- Les tests de validité utilisent `GetPartsInPart` avec la vraie géométrie et des pièces-sondes. Ils ne se fient plus aux boîtes englobantes, qui donnaient de faux positifs sous les arcs.

## P4 — Portail
- **Ouverture = intérieur du tableau** : la hauteur est de 6,6 studs et la largeur suit le cadrage. Le tirage posé n'a donc plus de double cadre.
- **Vue en direct (spike retenu)** :
  - Une SurfaceGui, avec `Adornee` sur l'ouverture, affiche un ViewportFrame et un WorldModel. Ils contiennent une copie locale de la destination.
  - La caméra est recalée sur l'œil du joueur, ce qui donne une **vraie parallaxe** (visible dans la vidéo).
  - Constat : un ViewportFrame **ne s'affiche pas** dans une SurfaceGui parentée à une pièce du Workspace. Il faut la placer dans la PlayerGui.
- **Limites documentées** :
  - Projection symétrique, non décentrée : ce n'est pas une fenêtre optique exacte en vue oblique.
  - Éclairage du ViewportFrame plat et sans ombres ; ciel remplacé par un dégradé.
  - La copie est statique : un changement dans la destination n'y apparaît pas.
  - L'option `Portal.LiveView = false` revient au recadrage de la photo réelle.
- **Cour** :
  - bacs plantés le long du chemin, haies basses, nappes de pelouse de teintes voisines ;
  - tableau de la galerie re-rendu depuis la cour retravaillée (asset 86488474445887) ;
  - pas de nouvelle salle.

## P5 — Intégrité
Tous les contrôles sont faits sur le serveur (`Server/PhotoServer.lua`) :
- **Débit** : limitation par remote, plus un verrou anti-réentrance.
- **Prises** :
  - pose de caméra validée : CFrame fini et orthonormé, fov entre 20 et 120, ratio entre 0,5 et 3, à moins de 6 studs de la tête ;
  - **re-classification serveur** de la prise ;
  - TTL de 120 s ;
  - au plus 2 prises en attente par joueur.
- **Pose** :
  - la prise est consommée tout de suite (pas de rejeu) ;
  - distance maximale de 45 studs ;
  - collisions (personnages en priorité) ;
  - **appuis du fragment vérifiés côté serveur** (un appui à chaque extrémité) ;
  - sol sous les tirages ;
  - quotas : 6 objets posés par joueur, 24 au total.
- **Traversée** :
  - la position annoncée par le client doit être à moins de 6 studs de la position répliquée ;
  - le joueur doit être dans l'ouverture, près du plan, et aller vers l'avant ;
  - délai de 1,5 s entre deux traversées ;
  - c'est **le serveur** qui déplace le personnage.
- **Nettoyage** : boucle de purge, nettoyage au départ d'un joueur et à la réapparition. Reset réservé à la démo (`Demo.AllowReset`).

**Tests réels** (`tools/security_tests.py`, en Play, appels faits depuis le client comme le ferait un client modifié) :

| Attaque | Résultat |
|---|---|
| 10 prises immédiates | 1 acceptée, 9 refusées (`débit`) |
| CFrame NaN / fov 1e9 / caméra à +200 | refusé (`format` / `valeurs` / `pose`) |
| Rejeu d'une prise posée | refusé (`capture`) |
| Pose après annulation | refusé (`capture`) |
| Pose NaN / dans le joueur / à 400 studs | refusé (`pose` / `joueur` / `distance`) |
| Escalier flottant sans appuis | refusé (`appuis`) |
| Traversée d'un faux portail / position lointaine | refusé (`portail`) |
| 30 prises espacées sans poser | 2 prises en attente au maximum |
| Réapparition avec une photo en main | prise annulée (2 → 1), état `Ready` |

Fuite : 10 cycles de prise et de pose, puis reset, donnent 708 → 708 instances.

**Limite assumée** : les captures restent **locales au client**. CaptureService renvoie un `rbxtemp://` qui n'est pas partageable. Les autres joueurs voient la structure et le cadre, mais pas l'image. Il n'y a pas de partage de textures en multijoueur.

## P6 — Parcours réel aux commandes
`tools/manual_run.py` n'envoie que des entrées joueur via MCP (`user_keyboard_input`, `user_mouse_input`) :
- W/S pour avancer et reculer ;
- ←/→ pour tourner ;
- clic droit maintenu pour viser, clic gauche pour déclencher ;
- E pour poser et confirmer, R pour pivoter, molette pour la distance.

Le script *lit* la caméra et l'aperçu (observation seule), puis corrige avec les touches, comme un joueur qui ajuste son cadrage.

| Segment | Résultat observé |
|---|---|
| 1. Photo de l'escalier depuis le spawn | Fragment ; posé aligné au milieu de la fosse (z ≈ 27,9) |
| 2. Traversée de la fosse | arrivée z = 43,9 ; photo du tableau depuis (−10,5 ; 39,2) : Portal, visible = 1 |
| 3. Portail posé de côté sur la plateforme, puis traversé | `cross=ok`, arrivée dans la cour (z monde 614,6) |
| 4. Photo du mur de la cour, posée devant soi | Plain ; le joueur est arrêté par le tirage (z 622,9) |

**Écarts à signaler honnêtement** :
- **Inclinaison de la vue** : Roblox n'a pas de touche native pour incliner la vue, et la souris de l'outil MCP ne fait pas de glisser caméra fiable. J'ai donc ajouté une **touche d'accessibilité de démo, Page préc. / Page suiv.** (`PhotoDemo.client.lua`). Ce n'est pas un contrôle du produit.
- **Montage** : la vidéo est faite de 4 segments, car l'outil limite chaque enregistrement à ≈ 30 s. Chaque segment reprend exactement là où le précédent s'arrête. Il n'y a ni coupe dans l'action ni retouche.
- **Où sert la PhotoDemoAPI** : seulement dans les tests automatisés (`playtest_photo.py`, `security_tests.py`) et dans le mode `--diag` (lecture). Le parcours final n'utilise pas `--diag`.
- **Ancien playtest automatisé** ([play/playtest.json](../../art/captures/gate-02b/play/playtest.json), via l'API, avant les correctifs finaux) : le second cycle après reset a vu ses poses refusées (`appuis`), à cause de la position du script. Je ne l'ai pas rejoué : le parcours manuel le remplace comme preuve.

## Performances (mesurées)
- 59,8 FPS avec Studio au premier plan, contre ≈ 15 FPS quand Studio est en arrière-plan : c'est le bridage de Studio.
- **Avec la vue de portail active** : 14,9 FPS (pire image 68 ms), mais mesuré **Studio en arrière-plan**, donc bridé. Je ne peux pas en conclure le coût réel. À remesurer avec la fenêtre au premier plan.
- Instances pendant le parcours : 772 côté serveur, 808 côté client (copie de la cour dans le ViewportFrame).

## Non testé
- Expérience publiée privée (tout a été fait en Play Studio).
- Deux clients : isolation des quotas et du reset, visibilité des structures chez un autre joueur.
- Expiration du TTL en conditions réelles, et nettoyage au départ d'un joueur (le code existe, il n'a pas été exercé).
- Coût de la vue en direct avec la fenêtre au premier plan.

## Assets
- Utilisés : `LIMI_InstantCameraV3` 126186643602049, `LIMI_HandKit` 89782202480214, les 6 sons, le tirage de la cour 86488474445887.
- **Assets permanents inutilisés** sur le compte : InstantCamera v1 et v2, Arms v1 et v2. Ils sont consignés dans `art/roblox_assets.json`.

## Prochaine action
Revue de Gate 02B par la direction. Ne pas démarrer Gate 03 (packaging, place vierge, multijoueur) sans accord.
