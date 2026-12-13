# FRTN Coaching

Application de coaching sportif et nutrition entre un coach et ses élèves.
Flutter (web, iOS, Android, macOS) + Firebase (Authentication, Firestore, Hosting).

- **App en ligne :** https://frtn-coaching-app.web.app
- **Projet Firebase :** `frtn-coaching-app`

## Fonctionnalités

**Coach**
- Tableau de bord : séances du jour, retours à valider, assiduité, programmes à renouveler.
- Élèves : création de compte (l'élève reçoit un email pour choisir son mot de passe), fiche, archivage.
- Séances, modèles de séances, programmes (avec bilan et renouvellement), plans de repas.
- Messagerie avec chaque élève.

**Élève**
- Programme en cours et bilan, séances (à venir, manquées, terminées) avec ressenti.
- Nutrition jour par jour, pesées et progression, emploi du temps.
- Profil modifiable, messagerie avec le coach.
- Un seul appareil connecté à la fois (vérifié par les règles Firestore).

## Structure

| Dossier | Contenu |
|---|---|
| `lib/screens/` | Écrans (élève à la racine, coach dans `coach/`) |
| `lib/services/` | Accès Firebase (auth, utilisateurs, séances, programmes…) |
| `lib/models/` | Modèles de données Firestore |
| `lib/utils/` | Calculs purs (stats, dates, règles), testés dans `test/` |
| `lib/widgets/`, `lib/theme/` | Composants et charte graphique (Barlow Condensed + Inter) |
| `firestore.rules` | Règles de sécurité Firestore |
| `firebase_templates/` | Modèle d'email « Choisir mon mot de passe » |
| `web/` | Page d'accueil web, icônes, écran de chargement |

## Développement

```sh
flutter pub get
flutter analyze
flutter test
flutter run -d chrome
```

## Mise en ligne

```sh
# Site web
flutter build web --release
firebase deploy --only hosting --project frtn-coaching-app --non-interactive

# Règles et index Firestore (après modification de firestore.rules)
firebase deploy --only firestore:rules,firestore:indexes --project frtn-coaching-app --non-interactive
```

## Compte coach

Un profil coach ne peut pas être créé depuis l'app. Dans la console Firebase,
créer le compte dans Authentication, puis le document `users/{uid}` avec
`role: "coach"`, `email`, `displayName`, `firstName`, `lastName`.
