# Statut — 2026-12-02
**Direction actuelle** : produit = système photographique instantané commercialisable ([PHOTO-SYSTEM-DEMO.md](PHOTO-SYSTEM-DEMO.md), [GATE-02B-BRIEF.md](GATE-02B-BRIEF.md)) ; la galerie sert de démonstration.

**Gate 02E** (expérience photographique continue) livrée en branche `feat/gate-02e-seamless-experience`, **en attente de revue**. Rapport : [reports/GATE-02E.md](reports/GATE-02E.md). Place Roblox **version 50**. Vidéos : `art/captures/gate-02e/run/parcours_complet.mp4`, `portail/traversees_7_cas.mp4`, `portail/comparaison_avant_apres_ralenti.mp4`.
- Fait : passage permanent (viaduc) au-dessus de la fosse ; portail = fenêtre optique exacte (projection décentrée) + franchissement dans la même image (position, regard, vitesse, hauteur conservés) validé par le serveur, garde des destinations ; éclairage de la vue étalonné sur la vraie cour ; traversée silencieuse + acoustique pierre ↔ plein air ; 7 cas de traversée réussis ; sécurité conservée ; 60 FPS ; nouveau parcours aux vraies commandes.
- Mesure : saut d'image au franchissement ×72 → ×10 (reste : ombres absentes de la vue, limite API).
- En attente de décision : corrections des mains P1–P7 (planche `art/captures/gate-02e/mains/`), ambiances sonores (téléversement).
- Non commencé : Gate 03. Ne pas démarrer sans accord.

## Historique Gate 02D
**Gate 02D** (viewmodel FPS) livrée en branche `feat/gate-02d-viewmodel-polish`, **en attente de validation finale**. Rapport : [reports/GATE-02D.md](reports/GATE-02D.md). Place Roblox **version 42**. Vidéo 60 FPS : `art/captures/gate-02d/play/manual_run.mp4`.
- Fait : mains riggées (Blender, 18 os/main, texture de détails ongles/plis, peau mate) téléversées (asset 108871185817889, révision 3) et intégrées (`ViewmodelRigged.lua`, poses générées `HandPoses.lua`) ; animations à ressorts (poids, idle, pression, éjection, atteinte, saisie du coin, transport, lâcher, retour — plus de pince dans le vide) ; tirage calculé depuis la main (écart mesuré 0) ; indications lisibles (pastille translucide) ; parcours réel rejoué ; 60 FPS inchangés.
- Secours : mains en capsules v4 via `Config.Viewmodel.Hands = "Capsules"` (tag `viewmodel-v4-capsules`).
- Limites : coutures de texture visibles en très gros plan, pas de normal map, appareil visible en bas d'écran pendant la visée (choix), expérience publiée non testée.
- Non commencé : Gate 03. Ne pas démarrer sans accord.

## Historique Gate 02C
**Gate 02C** (validation finale, recadrée sur la cohérence visuelle) livrée en branche `feat/gate-02c-final-validation`, **en attente de revue**. Rapport : [reports/GATE-02C.md](reports/GATE-02C.md). Vidéo : `art/captures/gate-02c/manual_run.mp4`.
- Fait : viewmodel v4 (prise à deux mains ajustée sur la géométrie, pouces au dos, index sur le déclencheur, tirage sortant par la fente du dessus, pince pouce/index lisible) ; parcours réel rejoué sans régression ; FPS au premier plan : 60 (plafond Studio) avec 0, 1 ou 2 portails et pendant la traversée, p99 ≈ 18 ms ; analyse documentée de la visibilité des photos (limite d'API, re-rendu recommandé pour le multijoueur) ; touches Page préc./suiv. réservées au dev (désactivées par défaut).
- Abandonné sur décision de la direction : tests multijoueur (démo solo filmée).
- Non testé : TTL réel, déconnexion, ancien test automatisé, expérience publiée, regard souris via l'outil.
- Non commencé : Gate 03. Ne pas démarrer sans accord.

## Historique Gate 02B
**Gate 02B** (Product Polish) livré en branche `feat/gate-02b-product-polish`, **en attente de revue**. Rapport : [reports/GATE-02B.md](reports/GATE-02B.md). Vidéo réelle avec son, jouée uniquement avec les entrées du joueur : `art/captures/gate-02b/manual_run.mp4`.
- Fait : appareil v3 (Blender) et mains articulées ; 6 sons intégrés (Approved) ; matérialisation progressive ; UI sans identifiants ; portail = intérieur du tableau avec vue 3D en direct (parallaxe) ; cour végétalisée et tableau re-rendu ; intégrité serveur (TTL, plafonds, débit, re-classification, appuis, collisions, quotas, traversée autorisée par le serveur) ; 15 attaques rejetées ; 10 cycles sans fuite ; parcours complet sans téléportation ni API.
- Écarts : touche Page préc./suiv. ajoutée pour incliner la vue (accessibilité de démo) ; vidéo en 4 segments enchaînés (limite d'outil ≈ 30 s).
- Non testé : expérience publiée privée, 2 clients, expiration TTL réelle, départ d'un joueur, coût de la vue en direct fenêtre au premier plan.
- Limites : captures locales au client (pas de partage d'image en multijoueur) ; vue de portail non optiquement exacte.
- Non commencé : Gate 03. Ne pas démarrer sans accord.

## Historique Gate 02
**Gate 02** livré en branche `feat/gate-02-photo-system`, **en attente de revue**. Rapport : [reports/GATE-02.md](reports/GATE-02.md). Vidéo réelle : `art/captures/gate-02/demo_parcours.mp4`.
- Fait : CaptureService prouvé (affichage écran, objet tenu, objet posé) ; appareil Blender original et viewmodel ; machine d'états complète ; classification par contenu visible (client et serveur) ; fragment escalier posé et traversé ; photo ordinaire solide ; tableau-portail traversé vers la cour `Courtyard01` ; reset, 10 cycles sans fuite ; 59,8 FPS (fenêtre au premier plan).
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
