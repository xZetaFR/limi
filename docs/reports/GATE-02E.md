# Rapport Gate 02E — Expérience photographique continue
Branche `feat/gate-02e-seamless-experience`, partie de `763b190` (place v42). 2026-12-04. Claude Code via Roblox Studio MCP.
Statut : **livré pour revue**.
- Rien n'est fusionné dans main et Gate 03 n'est pas commencée.
- L'appareil photo n'a pas été modifié ; aucun mesh n'a été téléversé ; les mains n'ont pas été retouchées (diagnostic seulement).

## Résumé
- **Passage permanent** au-dessus de la fosse : un viaduc à arc intégré à l'architecture. Le fragment escalier reste photographiable (le produit est inchangé) mais n'est plus requis.
- **Traversée du portail repensée** :
  - la vue est une vraie fenêtre optique (projection décentrée exacte) ;
  - le franchissement a lieu dans l'image même où l'œil atteint le seuil, en conservant position, regard, vitesse et hauteur ;
  - l'éclairage de la vue est étalonné sur la vraie cour ;
  - le serveur valide la traversée, et une garde serveur protège les destinations.
- **Mesuré sur le parcours joué aux vraies commandes** : le saut d'image au franchissement passe de **72×** la variation normale entre deux images (avant) à **10×** (après). Il ne reste que l'écart d'ombres et de contraste, détaillé plus bas.
- **Son** : aucun son de traversée par défaut ; seule l'acoustique de l'espace change (réverbération pierre ↔ plein air).
- **Mains** : planche de diagnostic sur captures réelles et 7 propositions, **en attente de votre validation**.

## 1. Passage permanent
Fichier : `src/LIMIBuild/Room01.lua`, section PASSAGE (salle reconstruite par `Build.Run`, de façon déterministe).
- Un viaduc à arc en béton, le matériau de la fosse, porte un tablier dallé posé **exactement au niveau des plateformes** : aucune marche.
- Les rives reprennent la bande de mosaïque d'eau du bord de la fosse, et les garde-corps sont ceux de l'escalier existant.
- Le passage est décalé vers le tableau-portail (x salle = -5).
- Captures : [passage/planche_passage.png](../../art/captures/gate-02e/passage/planche_passage.png), sous six angles (depuis le spawn, en approche, de côté, depuis la fosse, au retour, sur le tablier).

## 2. Traversée du portail
### Diagnostic de l'existant (vidéo « avant », même parcours)
Voir [franchissement_avant_images.png](../../art/captures/gate-02e/portail/franchissement_avant_images.png) et le ralenti ×4 [ralenti_x4_avant.mp4](../../art/captures/gate-02e/portail/ralenti_x4_avant.mp4).

1. **La vue n'était pas une fenêtre.** Sa caméra visait le centre du cadre avec un champ symétrique : l'image glissait et pivotait faussement quand on s'approchait de biais.
2. **Deux images montraient le dos beige du tirage.** L'œil franchissait le plan avant que le serveur ne déplace le personnage (aller-retour réseau). Le regard sautait ensuite.
3. **L'appareil et les mains passaient à travers la surface du portail.**
4. **L'éclairage de la vue était terne** par rapport à la vraie cour.
5. **Un son de traversée** était joué.

### Solution (fichiers `Client/PortalClient.lua`, `Server/PhotoServer.lua`, `Client/ViewmodelRigged.lua`)
- **Vue = fenêtre optique exacte.**
  - Une caméra de ViewportFrame est placée **perpendiculaire** au plan de l'ouverture, à l'œil transposé. La transposition est la même transformation que la traversée.
  - Le cadrage décentré d'une vraie fenêtre est obtenu en **décalant le ViewportFrame** dans la SurfaceGui. La projection d'un plan par une caméra perpendiculaire est affine, donc l'image posée sur ce plan est exacte quelle que soit la position de l'œil.
  - La SurfaceGui est portée par un plan local qui ne couvre que la partie de l'ouverture visible à l'écran. Sa densité de pixels s'adapte (environ 1100 px sur le côté visible), si bien que l'image reste nette jusqu'au seuil.
  - Je l'ai vérifié en image : l'arche, le chemin et les bacs restent alignés d'une image à l'autre pendant l'approche et l'observation de côté.
- **Franchissement dans la même image.**
  - Le déclenchement se fait sur l'**œil**, et non sur le centre du corps, à 0,12 stud du plan.
  - Le calcul tourne juste après la caméra Roblox et avant le rendu : personnage, caméra et vitesse sont transposés dans la même image. Aucune image n'est rendue derrière le tirage.
  - Le viewmodel est désormais calculé après la traversée, dans la même image.
- **Validation serveur** (protections conservées).
  - Le client demande la validation après s'être transposé.
  - Le serveur vérifie : portail réel, délai, débit, ouverture, proximité du plan, **arrivée annoncée = image exacte du départ annoncé**, cohérence avec la position répliquée.
  - En cas de refus, le client revient exactement à la pose d'avant.
  - **Garde serveur** : un joueur présent dans une destination sans traversée validée récente est renvoyé à sa dernière position sûre (après un délai de grâce de 1,5 s).
- **Geste de franchissement** : à l'approche du seuil (de 2,2 à 0,9 stud), l'appareil s'abaisse sous le cadre de la vue. Il ne traverse jamais la surface avant l'œil, puis remonte une fois dans la cour.
- **Étalonnage de l'éclairage de la vue** (`tools/portal_calib.py`). Depuis exactement le même point de vue, on compare la vue rendue et la vraie cour par zones (ciel, murs, pelouse, dalles), et l'outil ajuste la lumière ambiante, la lumière directionnelle, le dégradé du ciel et l'albédo des sols de la **copie**. Les gains sont scalaires, pour préserver la teinte.
  - Écart final : 5/255 au plus en luminance. Il reste une dominante bleue au sol (12 à 18/255 sur le bleu).
  - Comparaison : [etalonnage_comparaison.png](../../art/captures/gate-02e/portail/etalonnage_comparaison.png) (initial, étalonné, réel).
  - Valeurs dans `src/PhotoDemo/DemoConfig.lua` → `Portal.ViewLight`.

### Recette de la traversée
Lancée par `tools/portal_tests.py`. Chaque traversée est jouée au clavier (W, ←/→). Seule la préparation de chaque essai (pose du portail, replacement du joueur) passe par le harnais.

| Cas | Traversées | Serveur | Cour atteinte | Contrôle après | Rotation du regard au seuil | Image suivante (déplacement réel / attendu) |
|---|---|---|---|---|---|---|
| Face | 1 | ok | oui | oui | 0,00° | 0,19 / 0,27 stud |
| Diagonale | 1 | ok | oui | oui | 0,00° | 0,19 / 0,27 |
| Lent (impulsions) | 1 | ok | oui | oui | 0,00° | 0,11 / 0,27 * |
| Marche normale | 1 | ok | oui | oui | 0,00° | 0,15 / 0,27 |
| Course (WalkSpeed 26, posé par le harnais : la démo n'a pas de sprint) | 1 | ok | oui | oui | 0,00° | 0,34 / 0,46 |
| Caméra en mouvement (←/→ pendant le franchissement) | 1 | ok | oui | oui | 2,02° (= la rotation demandée) | 0,26 / 0,28 |
| Arrêt avant le seuil puis reprise | 1 | ok | oui | oui | 0,00° | 0,19 / 0,30 |

\* Dans le cas lent, la touche est relâchée au moment du seuil : le ralentissement est voulu.

Résultats communs :
- aucun déclenchement prématuré (l'arrêt avant le seuil ne déclenche rien) ;
- aucune traversée répétée ;
- aucun blocage ni perte de contrôle ;
- aucune erreur console.

Détails : [portail/tests.json](../../art/captures/gate-02e/portail/tests.json). Vidéo des 7 cas : [traversees_7_cas.mp4](../../art/captures/gate-02e/portail/traversees_7_cas.mp4).

**Sécurité** (`tools/security_tests.py`, `tools/portal_security.py`) :
- les 15 attaques de Gate 02B sont toujours rejetées ;
- arrivée annoncée incohérente → `position` ;
- demande loin de l'ouverture → `hors ouverture` ;
- auto-téléportation dans la cour → **renvoi en galerie** par la garde (z 610 → 42,5 en moins de 3 s).

## 3. Son
- **Aucun son de traversée par défaut** (`Portal.CrossSound = nil`). L'immersion repose sur la continuité.
- **Acoustique** :
  - galerie en `StoneRoom` (posé par `Build`) ;
  - la cour porte l'attribut `AmbientReverb = "Plain"`, appliqué à l'instant du franchissement ;
  - retour en `StoneRoom` à la réapparition.

  Ce comportement est vérifié en Play. Les pas du personnage (sons Roblox par défaut) changent donc de caractère.
- **Non fait, à décider** : de vraies ambiances (air extérieur discret, souffle de la galerie), avec une fuite sonore 3D de la cour par l'ouverture du portail. Il faudrait créer et **téléverser** deux sons, ce qui demande votre accord.

## 4. Mains : diagnostic, aucune modification
Planche : [mains/planche_diagnostic_mains.png](../../art/captures/gate-02e/mains/planche_diagnostic_mains.png). Elle repose sur 6 captures réelles en Play (FPS) et deux ralentis (saisie et transport ; lâcher et retour).

Constats principaux :
- pouce géant au premier plan, sans articulation lisible ;
- doigts en éventail et index en bâton ;
- **poignet cassé à environ 90°** et avant-bras nu, long et fin, quand le tirage est tenu ;
- la main en « bec » masque le coin de l'image ;
- les ongles font l'effet d'un autocollant ;
- **la teinte de la peau varie fortement** entre ombre et soleil (le viewmodel subit l'éclairage de la scène) ;
- au ralenti, le tirage oscille d'environ ±15° pendant le transport, et le poignet se tord pendant l'atteinte.

Propositions, **à valider avant toute action** :

| # | Correction | Ce qu'elle demande |
|---|---|---|
| P1 | Poignet et avant-bras | Retouche Blender + révision de l'asset |
| P2 | Doigts aplatis et effilés, articulations discrètes | Retouche Blender + révision de l'asset |
| P3 | Pouces moins dominants, appareil reculé | Poses + code |
| P4 | Maintien par la marge basse du tirage | Poses + code |
| P5 | Ongles | Texture (révision de l'asset) |
| P6 | Lumière d'appoint douce du viewmodel | Code |
| P7 | Transport amorti, atteinte sans torsion | Code |

## 5. Nouveau parcours
`tools/demo_run.py` : entrées réelles uniquement, sans téléportation ni API. Le parcours enchaîne :
1. spawn ;
2. traversée de la fosse par le passage ;
3. arrivée devant le tableau ;
4. visée et photo ;
5. tirage récupéré ;
6. pose au sol ;
7. observation à distance, puis pas de côté (la vue se recadre comme une fenêtre) ;
8. approche et traversée en marchant ;
9. marche et regard autour de soi dans la cour.

Vidéo **avec son** : [run/parcours_complet.mp4](../../art/captures/gate-02e/run/parcours_complet.mp4) (41,7 s). Le même parcours avec l'ancien portail : [avant/parcours_avant.mp4](../../art/captures/gate-02e/avant/parcours_avant.mp4).

## 6. Preuves visuelles
- Ralenti ×4 avant/après côte à côte : [portail/comparaison_avant_apres_ralenti.mp4](../../art/captures/gate-02e/portail/comparaison_avant_apres_ralenti.mp4).
- Ralentis séparés : `ralenti_x4_avant.mp4`, `ralenti_x4_apres.mp4`.
- Images du franchissement : `franchissement_avant_images.png`, `franchissement_apres_images.png`.
- Mesure de continuité (`tools/frame_jumps.py`) : au franchissement, l'écart moyen entre deux images consécutives vaut **70,5** avant (72× la médiane du parcours), contre **35,9** après (10×). Hors traversée, les rotations de caméra produisent des écarts du même ordre (6 à 9×).

## 7. Performances
Fichier [perf/perf.json](../../art/captures/gate-02e/perf/perf.json). Studio au premier plan, viewport 1197×628, i5-11400H, RTX 3050 Laptop, 16 Go.

| Scène | FPS | p95 ms | p99 ms |
|---|---|---|---|
| Galerie sans portail | 60,0 | 17,95 | 18,33 |
| Un portail visible | 59,8 | 17,85 | 18,40 |
| Deux portails visibles | 60,0 | 17,94 | 18,37 |
| Traversée | 60,0 | 18,17 | 18,63 |
| Cour | 59,8 | 17,89 | 18,23 |

Studio plafonne à 60 FPS ; la marge au-delà n'est pas mesurée.

## Limitations restantes (honnêtes)
| Limitation | Cause | Impact |
|---|---|---|
| **Pas d'ombres portées dans la vue** : au franchissement, ombres et contraste apparaissent d'un coup (saut ×10, contre ×72 avant) | Limite de l'API : un ViewportFrame n'a ni ombres ni éclairage global | Principal écart perceptible restant ; atténué par l'étalonnage, mais pas supprimable proprement sans truquage |
| Si l'on passe près d'un montant du cadre, la galerie visible autour du cadre disparaît au franchissement | Portail à sens unique : il n'y a pas de galerie côté cour | Faible : invisible quand on traverse vers le centre |
| La vitesse retombe à environ 70 % sur la première image après le franchissement (correction sur les 3 pas physiques suivants) | Le déplacement d'un assemblage réinitialise une partie de l'état du Humanoid | Faible : environ 0,08 stud de retard sur une image |
| L'appareil s'abaisse à l'approche du seuil | Choix : ne pas laisser l'appareil traverser la surface avant l'œil (le copier dans la vue serait coûteux) | Geste lisible, ce n'est pas un effet visuel |
| Pas de retour : le portail est à sens unique, et vu de dos l'ouverture est transparente | Choix produit inchangé | À décider pour Gate 03 |
| Étalonnage propre à cette cour et à cet éclairage | Les valeurs sont dans DemoConfig | À relancer (`portal_calib.py`) pour une autre destination |
| Dominante bleue résiduelle au sol de la vue (12 à 18/255 sur le bleu) | Le modèle d'éclairage du ViewportFrame est limité | Faible |
| Pas d'ambiance sonore réelle (seulement la réverbération) | Demanderait des sons à téléverser | À valider |
| Mains | Non retouchées (diagnostic seulement) | En attente de votre décision P1 à P7 |
| Expérience publiée, autres machines | Non testé | — |

## Outils ajoutés
- `tools/demo_run.py` : parcours aux vraies commandes.
- `tools/portal_harness.py`, `tools/portal_tests.py` : recette de la traversée.
- `tools/portal_calib.py` : étalonnage de la vue.
- `tools/portal_security.py` : sécurité de la traversée.
- `tools/frame_jumps.py` : mesure de continuité.
- `tools/hands_diag_sheet.py` : planche de diagnostic des mains.
- `tools/studio_mcp.py` : sélectionne désormais l'instance Studio qui a la place ouverte.

**Interrupteur de test** : la garde serveur peut être coupée par l'attribut Workspace `PhotoDevNoGuard`, posé par le serveur seulement (outil d'étalonnage).
