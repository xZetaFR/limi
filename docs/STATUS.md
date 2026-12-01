# Statut — 2026-12-02
**Direction actuelle** : produit = système photographique instantané commercialisable ([PHOTO-SYSTEM-DEMO.md](PHOTO-SYSTEM-DEMO.md), [GATE-02-BRIEF.md](GATE-02-BRIEF.md)) ; la galerie sert de démonstration. Plus de jeu complet.

**Gate 02** livré en branche `feat/gate-02-photo-system`, **en attente de revue**. Rapport : [reports/GATE-02.md](reports/GATE-02.md). Vidéo réelle : `art/captures/gate-02/demo_parcours.mp4`.
- Fait : CaptureService prouvé (affichage écran, objet tenu, objet posé) ; appareil Blender original et viewmodel ; machine d'états complète ; classification par contenu visible (client et serveur) ; fragment escalier posé et traversé ; photo ordinaire solide ; tableau-portail traversé vers la cour `Courtyard01` ; reset, 10 cycles sans fuite ; 59,8 FPS (fenêtre au premier plan).
- En attente : sons originaux générés mais non téléversés (dossier `art/audio` à autoriser dans les permissions MCP).
- Points faibles : bras du viewmodel, portail non optique (image capturée + déplacement), captures locales.
- Non commencé : Gate 03 (packaging, import en place vierge, multijoueur). Ne pas démarrer sans accord.

## Historique
Gate 01C (`feat/gate-01c-art-pass`) accepté comme fondation provisoire ([reports/GATE-01C.md](reports/GATE-01C.md)).

**Direction actuelle** : démonstrateur de mécanique photo commercialisable ([PHOTO-SYSTEM-DEMO.md](PHOTO-SYSTEM-DEMO.md)), plus un jeu complet.

Gate 01C (passe artistique, Lot A) livré en branche `feat/gate-01c-art-pass`, **en attente de revue**. Rapport : [reports/GATE-01C.md](reports/GATE-01C.md).
- Fait : escalier à palier photographiable, baies rectangulaires sous arcs, rives interrompues (13 studs, testé), arc rapproché, deux grands cadres, matériaux ivoire, fill chaud A/B, meshes adoucis, place sauvegardée (v7).
- Non commencé : Lot B (système photo), Lot C (packaging). Ne pas démarrer Gate 02 sans accord.
- À noter : captures limitées à la taille du viewport Studio (pas de 1080p sans agrandir la vue).

## Historique Gate 01B
Gate 01B (fidélité visuelle) livré en branche `feat/gate-01b-visual-fidelity`, **en attente de revue**. Rapport : [reports/GATE-01B.md](reports/GATE-01B.md). Gate 01 : [reports/GATE-01.md](reports/GATE-01.md).

**Validé par la direction** :
- Roblox ; liminal ; appareil photo ; inspiration mécanique Viewfinder/Superliminal ;
- jeu avec sortie et progression cohérente ; salles originales ;
- DA en premier ; production via Claude, Roblox MCP et Blender MCP ; retours à chaque étape ;
- fondation technique Gate 01 ;
- **REF-01 approuvée** comme référence artistique officielle (`art/references/REF-01.png`, voir ART-DIRECTION).

**Proposé, non validé** :
- nom LIMI, Centre des images, nombre et durée des salles, ordre exact, contrôles, solo ;
- rendu Gate 01B : lumière « Matin », matériaux PBR maison, fosse pleine largeur sans rives latérales, passerelle à Y 5.

**Fait** :
- Salle 01 v2 générée (`LIMINAL.rbxl`, `Workspace/Environment/Room01`) : voûte, arcs, baies, alcôve ouverte ;
- 5 MaterialVariant originaux (sources Blender dans `art/materials`) ;
- 3 tirages originaux (`art/prints`) ;
- captures Edit et Play dans `art/captures/gate-01b` ;
- déplacements et sauts validés en Play par l'utilisateur ; 3 poses de passerelle franchissables ; remontée depuis la fosse et l'alcôve vérifiée ; 60 FPS.

**À vérifier / blocages** :
- arêtes non adoucies ;
- capture géométrique et découpe à confirmer (Gate 02).

**Prochaine action** : revue Gate 01B et décision sur les rives latérales (écart de composition principal). Ne pas démarrer Gate 02 sans accord.
