# Planning des commerciaux

Planning partagé de présence des commerciaux sur deux points de vente : grille de la semaine, renforts d'un site vers l'autre, vue de couverture, congés avec recommandations et demandes d'absence à valider.

- Page statique (`index.html`) publiée par GitHub Pages.
- Données dans Supabase, mises à jour en direct entre les écrans ouverts.
- Connexion par lien envoyé par e-mail, réservée aux adresses ajoutées dans **Règles > Membres**.
- Aucune donnée personnelle dans ce dépôt : l'équipe, les calendriers et le planning sont dans la base.

## Mise en place

0. **Dépôt** : créer le dépôt public `nba-planning` sur GitHub et y déposer `index.html`, `config.js`, `README.md` et le dossier `supabase/`.
1. **Supabase** : créer un projet (région Europe), puis dans *SQL Editor* exécuter `supabase/setup.sql`, puis le fichier de données initiales fourni à part (gardé hors du dépôt), après y avoir mis les adresses des responsables.
2. **E-mails** : dans *Authentication > Emails > SMTP Settings*, activer un SMTP personnalisé (Brevo gratuit, ou la messagerie de l'entreprise). Sans cela, Supabase n'envoie les liens qu'aux membres de l'équipe Supabase, 2 par heure.
3. **Adresse du site** : dans *Authentication > URL Configuration*, mettre l'adresse GitHub Pages dans *Site URL* et dans *Redirect URLs*.
4. **Facultatif** : dans le modèle d'e-mail *Magic Link*, ajouter `{{ .Token }}` pour que le message contienne aussi un code à saisir (pratique sur téléphone).
5. **config.js** : renseigner `url` et `key` (clé *anon* ou *publishable*, jamais la clé *service_role*).
6. **GitHub Pages** : *Settings > Pages > Build and deployment*, source *Deploy from a branch*, branche `main`, dossier `/ (root)`.

## Droits

| Qui | Peut |
|---|---|
| Commercial (membre) | voir le planning, modifier les cases, poser des absences, faire et retirer ses demandes |
| Responsable (admin) | en plus : accepter ou refuser les demandes, changer les règles, gérer l'équipe et les membres |

Ces droits sont appliqués par la base (règles RLS dans `supabase/setup.sql`), pas seulement par la page.
