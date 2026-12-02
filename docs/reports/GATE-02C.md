# Rapport Gate 02C — Validation finale et cohérence visuelle
Branche `feat/gate-02c-final-validation`, partie de `82815e3` (Gate 02B, place v32). 2026-12-02. Claude Code via Roblox Studio MCP.
Statut : **livré pour revue, non validé**. Rien n'est fusionné dans main et Gate 03 n'est pas commencée.

## Changement de périmètre en cours de gate
La direction a recadré la gate pendant son exécution :
- **La démo reste solo**, filmée et publiée en vidéo. Les tests multijoueur sont abandonnés.
- **La priorité devient la cohérence visuelle**, en particulier les mains qui tiennent l'appareil.

Ce rapport sépare ce qui est **testé**, ce qui est **théoriquement supporté** et ce qui est **non fait**.

## 1. Cohérence visuelle du viewmodel (priorité)
### Constat sur la v3 (Gate 02B)
Voir [viewmodel_v3_avant.png](../../art/captures/gate-02c/viewmodel_v3_avant.png) :
- **Appareil flottant** : on ne voyait que deux doigts de la main droite sur le dessus, et aucune prise visible.
- **Éjection de profil** : l'appareil pivotait de 62° pour laisser sortir le papier par l'avant. Cela laissait voir un flanc nu et un avant-bras noir en bâton.
- **Main gauche** : quatre doigts droits et parallèles (« saucisses ») qui ne pinçaient rien de façon lisible.

### Correctifs (v4)
- **Prise à deux mains ajustée sur la géométrie** :
  - paumes sur les flancs, talon de la main dépassant derrière ;
  - pouces au dos du boîtier ;
  - index droit sur le déclencheur ;
  - autres doigts enroulés sur l'avant, cachés par le boîtier.
- **Méthode d'ajustement** : les prises sont **calculées hors ligne** par [tools/fit_hands.lua](../../tools/fit_hands.lua).
  - On optimise 6 degrés de liberté du poignet, plus les articulations des doigts (`HandRig.fit`).
  - Les cibles sont posées sur la vraie géométrie de l'appareil.
  - L'optimisation pénalise la pénétration et l'écart à une orientation naturelle de la main.
  - Les résultats sont figés en constantes dans `Client/Viewmodel.lua`. Aucun coût à l'exécution, sauf le réajustement de l'index au déclenchement.
- **Fente sur le dessus** : le tirage monte hors du boîtier, face image vers le joueur. L'appareil n'a plus besoin de pivoter.
- **Pince lisible** : la main gauche quitte le boîtier et pince le coin haut-gauche du tirage. Le pouce est devant, l'index derrière, la main est de profil et l'avant-bras vient du bas-gauche. Ensuite, la main reste **attachée au tirage**, sans glissement.
- **Trajets de la main** : la main passe devant le boîtier, jamais à travers.
- **Manches** : gris graphite avec le matériau Fabric, au lieu d'un noir plein.

### Résidus d'ajustement et limites
Les doigts avant de la main droite gardent 3 à 4 cm d'écart à leur cible. Ils sont cachés derrière le boîtier en vue joueur. Les autres cibles sont à 2 mm ou moins.

Limites restantes : mains en primitives (capsules), sans maillage skinné ; les pouces restent un peu épais.

### Preuves
- Poses en Edit : [viewmodel_v4_poses.png](../../art/captures/gate-02c/viewmodel_v4_poses.png). Vue en main, déclenchement, éjection, tirage tenu, aperçu de pose. Rendu à l'échelle ×4 autour de l'œil, ce qui donne une projection identique sans plan de coupe proche ; outil : `tools/vm_preview.py`.
- Contrôle sous d'autres angles (face, côtés, dessus) : [viewmodel_v4_controle_angles.png](../../art/captures/gate-02c/viewmodel_v4_controle_angles.png).
- Séquence réelle en Play : [viewmodel_v4_play_sequence.png](../../art/captures/gate-02c/viewmodel_v4_play_sequence.png).

## 2. Parcours réel rejoué (non-régression)
`tools/manual_run.py` a été rejoué avec le nouveau viewmodel. Il n'envoie que des entrées joueur, sans téléportation ni API, et Studio était au premier plan.

| Segment | Résultat |
|---|---|
| Escalier photographié | Fragment, posé aligné (z 27,9) |
| Fosse traversée | z 44,4 |
| Tableau photographié | Portal, visible = 1 |
| Portail posé et traversé | `cross=ok`, cour z 614,6 |
| Mur de la cour | Plain, posé ; le joueur est bloqué (z 622,95) |

Fichiers :
- Vidéo avec son : [manual_run.mp4](../../art/captures/gate-02c/manual_run.mp4) (65,8 s) ;
- planche : [planche_manual_run.png](../../art/captures/gate-02c/planche_manual_run.png) ;
- images : [stills/](../../art/captures/gate-02c/stills/) ;
- journal : [manual_run.json](../../art/captures/gate-02c/manual_run.json).

Ce parcours couvre les captures demandées en §6 de la brief : appareil en main, éjection, tirage tenu, aperçu, escalier matérialisé, portail de face et de biais, mur matérialisé. La seule exception est la vue d'un 2e joueur, abandonnée.

## 3. Performances (testé, fenêtre au premier plan)
Machine :
- CPU Intel Core i5-11400H ;
- GPU NVIDIA RTX 3050 Laptop, plus Intel UHD ;
- 16 Go de RAM ;
- écran 1920×1080 à 144 Hz.

Mesures en Play Studio, viewport 1197×628, Studio activé au premier plan avant chaque mesure. Chaque mesure dure 5 s. Script : `tools/perf_test.py`. Résultats bruts : [perf.json](../../art/captures/gate-02c/perf.json).

| Scène | FPS | moy. ms | p95 ms | p99 ms | max ms |
|---|---|---|---|---|---|
| Galerie, sans portail | 59,8 | 16,67 | 17,80 | 18,34 | 18,5 |
| Un portail visible (vue en direct) | 59,8 | 16,67 | 17,93 | 18,55 | 19,0 |
| Deux portails visibles | 60,0 | 16,67 | 18,00 | 18,28 | 19,1 |
| Traversée d'un portail (dans la fenêtre) | 59,8 | 16,67 | 17,80 | 18,18 | 18,7 |
| Dans la cour | 59,8 | 16,66 | 17,91 | 18,31 | 18,4 |

**Lecture honnête** :
- Studio plafonne à 60 FPS. Toutes les scènes tiennent ce plafond, sans pic au-delà de 19 ms.
- Ces mesures **ne montrent pas la marge** au-delà de 60 FPS. Elles ne valent que pour cette machine et ce viewport.
- Le chiffre précédent de 14,9 FPS (Gate 02B) venait de Studio en arrière-plan. **Il est invalide** comme mesure du coût du portail.
- Le cas « deux joueurs actifs » n'a pas été mesuré (multijoueur abandonné).

## 4. Visibilité des photographies pour les autres joueurs (analyse documentaire, rien implémenté)
Sources : documentation officielle Roblox, consultée le 2026-12-02 via le MCP. Pages `CaptureService`, `Capture`, `EditableImage` et `AssetService`.

### Cause
Il s'agit d'abord d'une **limitation de l'API**, que l'architecture actuelle a acceptée en connaissance de cause. Ce n'est pas un problème de réplication.
- `CaptureService:CaptureScreenshot` crée « a **temporary** `contentId` ». Ce type de capture « will not be accessible via `ReadCapturesFromGalleryAsync()` or be uploadable via `UploadCaptureAsync()` ».
- `Capture.LocalId` est de la forme `rbxtemp://<key>` et désigne un fichier du **stockage local** de l'appareil.
- La chaîne `rbxtemp://…` se réplique sans difficulté. En revanche, elle ne se résout sur aucun autre client, car le fichier n'existe que sur l'appareil qui a pris la photo.
- Notre serveur ne réplique donc que ce qui est partageable : la structure, le cadre, la pose de prise de vue et le recadrage.

### Options
| Option | Support officiel | Fiabilité | Coût / risque | Avis |
|---|---|---|---|---|
| **Garder l'image locale** (actuel) | oui | élevée | aucun | adapté à la démo solo filmée |
| **Re-rendu par chaque client** : pose de caméra répliquée, puis vue reconstruite en ViewportFrame (même technique que la vue de portail) | oui (API standard) | bonne | image non identique au pixel près : éclairage du ViewportFrame, objets dynamiques | **option recommandée** pour un produit multijoueur |
| **Upload de capture de galerie** (`TakeScreenshotCaptureAsync`, sauvegarde, permission, `UploadCaptureAsync`) | oui | moyenne | 2 demandes au joueur, questionnaire de maturité, modération, quotas, délai pouvant atteindre plusieurs minutes | possible comme fonction optionnelle de partage, pas pour la mécanique instantanée |
| **Transfert de pixels** (`EditableImage`) | partiel : rien ne dit que `rbxtemp://` est accepté | non vérifiée | option « Allow Mesh / Image APIs », budgets mémoire, bande passante, image utilisateur non modérée | **écarté** : la brief interdit un contournement fragile |

Aucune de ces options n'a été implémentée ni testée. Le tableau repose uniquement sur la documentation.

## 5. Contrôles
- **Page préc. / Page suiv.** : ce sont désormais des **outils de développement désactivés par défaut**. Ils ne s'activent que si l'attribut Workspace `LIMIDevPitchKeys` vaut true. `manual_run.py` le pose en début de session, car les outils MCP ne peuvent pas injecter le regard souris. Un joueur utilise la souris.
- **Caméra native** : les flèches ↑/↓ font marcher et ←/→ font tourner (constaté en 02B). Le regard à la souris n'est pas injectable par le MCP et n'a donc **pas été testé par l'outil**. Il sera vérifié par la direction pendant le tournage.
- **Expérience publiée privée** : **non testée**. Aucune publication n'a été faite, ce qui demanderait l'accord de la direction.

## 6. Multijoueur et cycle de vie
- **Multijoueur** : **abandonné sur décision de la direction**.
  - Fait avant l'abandon : une vraie session Studio « serveur + 2 clients » a été lancée via `StudioTestService:ExecuteMultiplayerTestAsync` depuis le MCP. Trois processus distincts tournaient, chacun piloté par son identifiant MCP.
  - Le test (`tools/mp_test.py`) a été interrompu avant tout résultat. Il est marqué NON VALIDÉ.
- **Non fait**, toujours en suspens :
  - expiration réelle du TTL de 120 s ;
  - nettoyage à la déconnexion ;
  - rejeu de l'ancien test automatisé (second cycle refusé pour cause d'`appuis` en 02B).

  La logique existe dans le code (boucle de purge toutes les 10 s, `PlayerRemoving`), mais elle n'a pas été exercée.

## Limitations restantes et impact commercial
| Limitation | Statut | Impact commercial |
|---|---|---|
| Image visible seulement par le photographe | limite de l'API (testée en solo, documentée) | nul pour une démo solo ; à résoudre par re-rendu pour un produit multijoueur |
| Multijoueur non validé | non testé | bloquant pour vendre un module multijoueur ; sans effet sur la vidéo |
| Vue de portail non optiquement exacte (projection symétrique, éclairage plat) | testée, documentée en 02B | faible ; visible seulement en vue très oblique |
| Mains en primitives | testé visuellement | moyen ; lisible, mais moins fin qu'un modèle skinné |
| Marge de performance au-delà de 60 FPS inconnue | mesuré au plafond | faible sur cette machine ; à mesurer sur mobile ou une config modeste |
| TTL, déconnexion, ancien test | non testé | faible pour la démo ; à valider avant de vendre le module |
| Expérience publiée | non testée | à faire avant toute diffusion jouable |

## Assets
Aucun nouvel asset n'a été téléversé pendant cette gate. La fente supérieure est une pièce créée par le script ; les mains utilisent le `LIMI_HandKit` existant.

## Prochaine action
Revue visuelle de la direction, sur la vidéo et les planches. Arrêt pour validation humaine. Gate 03 non commencée.
