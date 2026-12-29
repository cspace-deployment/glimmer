# Customizations to Blacklight for UC Berkeley Museums

This repo contains a customized Blacklight application. It is basically a fork of the initial UCB museum [radiance](https://github.com/cspace-deployment/radiance) portals that were customized by John Lowe, upgraded to Blacklight 8 and Rails 7.

For developers and ops: the [CollectionSpace hosting inventory](https://drive.google.com/file/d/1l4In1IwlmcXnb_7g05Sk5YJgMP3r6OQR/view) (PDF; UC Berkeley sign-in
required) lists what runs today on the hosts of Glimmer, Solr, the ETL and the legacy webapps.

Blacklight is a Ruby on Rails application. Refer to the Blacklight project documention for details about how to maintain and deploy applications of this sort:  http://projectblacklight.org/

## Dependencies

* Ruby 3.3.x
* Rails 7.x
* Blacklight version 8.x

* Node v14.x or later (JS minifier gem `terser` requires a JavaScript runtime)

* Python (for running the tenant installer script)

## Local development

### Installing a museum tenant

The `portal` directory is where the application lives. Running the following script will copy shared files from `ucb_extras/common` into `portal`, then copy tenant-specific files from `ucb_extras/<TENANT>` into `portal`.

For example, to install the BAMPFA portal execute this from the `glimmer` directory:

```python ./ucb_utils/tenant_installer.py bampfa```

### Running unit tests

Unit tests are written in rspec. The unit tests for each museum tenant consist of shared specs from `ucb_extras/common` and tenant-specific specs from `ucb_extras/<TENANT>`.

* Install a museum tenant (see above)
* `bundle exec rspec`

A few JavaScript modules have tests for Node's own test runner (Node 22 or later), run from the `glimmer` directory without installing a tenant:

* `node --test ucb_extras/common/spec/javascript/*.test.mjs`

### Compiling front-end assets

Most assets are managed using importmaps, but some legacy Javascript/CSS requires the use of Sprockets.

Assets must be compiled after installing a tenant and after making changes to CSS or JavaScript files:

* `cd portal`
* `bin/rails assets:precompile`

### Starting the Rails server

* Install a museum tenant (see above)
* Compile the assets (see above)
* `bin/rails s`

## Image server URL

Images, derivatives, PDFs and 3-D files are linked as `<IMAGESERVER_URL>/blobs/<csid>/...`. The base URL comes from the `IMAGESERVER_URL` environment variable, read once at boot (`ucb_extras/common/config/initializers/imageserver.rb`). When it's unset or empty, each museum uses the legacy imageserver, `https://webapps.cspace.berkeley.edu/<museum>/imageserver`.

PAHMA's audio and video don't use it. They are linked by a relative path, `/cspace-services/blobs/<csid>/content`, so each portal's own Apache vhost must proxy `/cspace-services/blobs` to its CollectionSpace.

On a server, set it in the museum's Apache vhost and restart the app:

```apache
SetEnv IMAGESERVER_URL "https://images.example.org/pahma/imageserver"
```

### Cinefiles' PDFs

A signed-in reader's PDF links go to the portal itself, `/catalog/<document ID>/pdf/linked` or `.../pdf/inline`. The portal records the opening, then redirects to the image server with a link signed for 15 minutes (HMP-537). A reader who isn't signed in still gets public PDFs straight from the image server, and nothing is recorded.

**The record** is the `pdf_openings` table in the portal's database: the reader's account ID, the document, `inline` or `linked`, and the time. It never has the email address. The viewer on a document's page opens the PDF as soon as the page loads, so each visit to a page with a PDF adds an `inline` row. If a row can't be saved, the PDF still opens, and the log says `PDF opening not recorded`.

`relink.sh` doesn't run migrations in a `prod` install, so create the table by hand, on QA first, **before** deploying this version. Otherwise PDFs open but nobody is recorded. Back up the database (once the deploy is checked, delete the copy and any `-shm` and `-wal` files with its name: it holds reader accounts). In the portal's directory, run `mkdir -p db/migrate`, because the server's permanent `db` folder may not have one, and copy `portal/db/migrate/20261228190000_create_pdf_openings.rb` into it. Then:

* `bin/rails db:migrate:up VERSION=20261228190000 RAILS_ENV=production`

**Rows are kept for one year.** The sign-up page promises this, so schedule the cleanup when you deploy. As `app_cspace`, first run it by hand:

* `cd ~/projects/search_cinefiles && bin/rails pdf_openings:delete_expired RAILS_ENV=production`

It prints how many rows it deleted. Then add it to `app_cspace`'s crontab, every day at 01:15, after Monday's `dbcleanup-aws.sh` (choose a log file that `app_cspace` can write to):

```
15 1 * * * /bin/bash -l -c 'cd ~/projects/search_cinefiles && bin/rails pdf_openings:delete_expired RAILS_ENV=production' >> <log file> 2>&1
```

`dbcleanup-aws.sh` copies the whole database to S3 every week, these rows included. The sign-up page says backup copies are kept for up to six months more, so the backups must keep expiring within that time: in production, a rule on the bucket deletes them after 180 days. Snapshots of the server's disks hold the database too, and must not be kept longer than that either.

**The signing key** goes in the portal's encrypted credentials, never in git, and must match the one in Serena:

```yaml
pdf_link_signing:
  kid: <the key's ID>
  key: <the key, at least 32 characters>
```

Without it, links aren't signed. The legacy imageserver doesn't check signatures, so this can be deployed before the key exists. Serena refuses restricted PDFs without one.

### PAHMA's 3D textures

A 3D model's texture addresses are written inside its X3D file and point to the legacy imageserver, which the browser can't use from another server (no CORS header on its redirect). So when `IMAGESERVER_URL` is another server, PAHMA's portal doesn't give the viewer the model's address directly: `ucb_extras/common/app/javascript/x3d_textures.js` fetches the model, rewrites the legacy address of each texture that the image server serves, and gives the viewer the result. A texture the image server won't serve keeps its legacy address, and the model stays black, as before. If the model can't be fetched, the viewer gets its original address. With the legacy imageserver, the viewer loads the model itself, as before (HMP-529).

### Switching between image servers

`ucb_utils/imageserver-switch.sh` switches a deployment between the legacy imageserver and other ones. The vhost holds one `SetEnv IMAGESERVER_URL` line per server, with all but one of them commented out. The script only chooses among those lines; add a new server's line by hand. Run it as a user with sudo (not `app_cspace`), from the deployed copy of this repo:

* `ucb_utils/imageserver-switch.sh status`: show the lines and the value the running app has
* `ucb_utils/imageserver-switch.sh -n legacy`: preview a switch (shows the diff, changes nothing)
* `ucb_utils/imageserver-switch.sh legacy` or `... new`: back up the vhost, switch, run `apache2ctl configtest` (restoring the backup if it fails), then ask before reloading Apache and restarting the app. Answering no restores the backup. `new` works only when there's one line besides the legacy one.
* `ucb_utils/imageserver-switch.sh use images.example.org`: the same, for the line with that hostname. Use it when the vhost has more than two lines.

The defaults are `-c /etc/apache2/sites-available/portal-qa.conf` and `-m pahma` (the app at `~app_cspace/projects/search_pahma`). Pass them for other vhosts or museums. After a switch, load a page so the app restarts, then run `status`.

## PAHMA's results map

"Map these search results" opens one of two maps, chosen by the `MAP_PROVIDER` environment variable, read once at boot (`ucb_extras/pahma/config/initializers/map_provider.rb`):

* `leaflet` (the default, also used for an unknown value): the portal's own map.
* `berkeleymapper`: [Berkeley Mapper](https://github.com/BNHM/berkeleymapper), a separate site. The visitor leaves the portal, and Berkeley Mapper's server downloads the records from it.

`BERKELEY_MAPPER_URL` says which Berkeley Mapper to use. When it's unset, that's the public one, `https://berkeleymapper.berkeley.edu`.

Both maps show the same public fields of the same records, at most 2,000 (`MapSearch`).

On a server, set them in the museum's Apache vhost, reload Apache and restart the app. To switch back, change the value or comment out the line, then do the same:

```apache
SetEnv MAP_PROVIDER "berkeleymapper"
```

The portal writes no files for Berkeley Mapper. It makes both when asked: `/berkeley_mapper/records`, whose address holds the signed search and works for an hour, and `/berkeley_mapper/settings`, which holds no records. So Berkeley Mapper's server must be able to reach the portal, and reloading a map after an hour fails; open it again from the search. With `leaflet`, both addresses answer 404.

To try it locally, run Berkeley Mapper on your own computer too, because the public one can't reach your portal. In its folder, `npm ci && npm run build && HOST=127.0.0.1 PORT=4173 node server/static-server.mjs`; then start the portal with `MAP_PROVIDER=berkeleymapper BERKELEY_MAPPER_URL=http://localhost:4173 bin/rails s`.
