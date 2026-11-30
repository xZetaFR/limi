# Salle 01 — Galerie des tirages
Intention : un premier moment « impossible » sans consigne longue. Une galerie moderniste de conservation photographique, à deux rives, surplombe une fosse technique sèche. Une passerelle d'entretien latérale fournit le fragment utile. L'ouverture de sortie est visible dès l'entrée. Pas de piscine réelle nécessaire.
 
## Implantation Gate 01B (REF-01, en vigueur)
Le générateur `src/LIMIBuild/Room01.lua` fait référence. Les cotes reprennent celles de la v0 ci-dessous, avec ces changements :
- **Nef** : 48 de large × 48 de long, voûte en berceau qui naît à 17 et culmine à 41.
- **Arcs doubleaux** à Z 12 et 44,5.
- **Zones** : plateforme d'entrée Z 0–20 (point d'apparition à Z 10, au plus près de la rive), fosse Z 20–36 de 12 de profondeur, plateforme de sortie Z 36–48.
- **Porte de sortie** : 6 × 8,5.
- **Fenêtres** : 4 baies cintrées à gauche.
- **Passerelle source** : ouverte, 20 × 5, tablier à Y 5. Elle est dans l'alcôve cintrée de droite (Z 18–38), hors de portée de saut.
- **Pas de rives latérales le long de la fosse**, sinon le joueur pourrait contourner l'énigme.

## Implantation proposée v0 (studs, historique)
Enveloppe 48 × 64, hauteur 22. Axe de progression Z. Plateforme entrée : Z 0–20 ; vide : Z 20–36 ; plateforme sortie : Z 36–64. Passerelle source sur côté droit : ~20 × 5, cadrable depuis l'entrée, suffisamment longue pour franchir les 16 studs après pose. Garantir au moins 2 studs de recouvrement de chaque côté. La passerelle source ne donne pas d'accès direct à la sortie (alcôve séparée). Plan en art/room-01-plan.svg. Destination centrée, vraie porte dans un retrait profond. Fenêtre haute à gauche, lumière rasante. Bande de carrelage vert eau, murs ivoire, garde-corps fin où utile. Fosse récupérable, sans mort punitive.
 
## Composition REF-01
Vue FPS depuis l'entrée, objectif naturel, premier plan de pierre claire et jointures discrètes, vide central lisible, passerelle latérale et sortie visibles simultanément, lumière naturelle. Galerie de tirages avec quelques cadres intégrés sans photos de tiers. Pas de caméra ultra grand-angle, de monumentalité irréalisable, de HUD ou d'appareil dans la référence architecturale.
 
## Test futur
Photo du fragment réel, prévisualisation, pose à travers le vide, collision praticable, sortie atteignable. Au moins trois poses différentes fonctionnelles. Photo insuffisante : ne pas bloquer, possibilité de reprendre/annuler. Tester la chute et reset. Pas d'énigme supplémentaire avant validation.
