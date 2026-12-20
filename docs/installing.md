# Installing and Running

The easiest way to run it is with [Docker Compose](https://docs.docker.com/compose/install/#install-compose) using the pre-built image following these steps.

## Memory and hardware requirements

Photonix runs several background processes and, while analysing photos, loads machine-learning models (face, object, style and others). Based on measurements in Docker (`ENV=prd`) analysing 20 megapixel sample photos, plan for the following minimum RAM:

| Configuration | Idle RAM | Peak while analysing | Recommended minimum RAM |
| ------------- | -------: | -------------------: | ----------------------: |
| No classifiers (`CLASSIFICATION_DISABLED=1`, `GUNICORN_WORKERS=2`) | ~0.6 GB | — | 1 GB |
| Low-memory mode (`LOW_MEMORY=1`), object detection off in Library settings | ~0.6 GB | ~3.3 GB | 4 GB |
| Low-memory mode (`LOW_MEMORY=1`), all classifiers on | ~0.6 GB | ~5.1 GB | 5 GB+ (5 GB leaves little headroom) |
| Default layout (`LOW_MEMORY` unset, seven classifier processes) | ~1.3 GB | > 6 GB | > 6 GB |

In low-memory mode (`LOW_MEMORY=1`), Photonix runs a single classification process with one model loaded at a time, and reduces web, thumbnail and RAW workers (`GUNICORN_WORKERS=2`, `THUMBNAIL_WORKERS=1`, `RAW_WORKERS=1`). Large imports take longer, but memory usage stays predictable. Do not start the per-classifier processes manually alongside `LOW_MEMORY=1` — pick one layout via the environment variable. See [Configuration](configuration.md#environment-variables) for all memory and worker tuning options.

## Installing Docker and Docker Compose

You'll first need to install Docker and Docker Compose if you don't already have them.

- [Docker installation instructions](https://docs.docker.com/get-docker/)
- [Docker Compose installation instructions](https://docs.docker.com/compose/install/)

Installing these on recent versions of Debian, Ubuntu or Raspberry Pi OS can be done with the following commands and then logging out and back in.

    sudo apt update
    sudo apt install docker.io docker-compose
    sudo usermod -aG docker $USER

If `usermod` is not available on your system then you can do it the manual way and edit `/etc/group` adding your username to end of the line that starts with `docker:`.

Finally check Docker is running and you have the right permissions by running the following. You should see some table headings beginning with `CONTAINER ID` but you won't have any actual containers running yet.

    docker ps

If you still don't have permission, you may need to restart the whole machine.

## Setting up

Create a new directory to run inside.

    mkdir photonix
    cd photonix

Download the example Docker Compose file. This works for x86/amd64 and arm32/arm64/Raspberry Pi architectures.

    curl https://raw.githubusercontent.com/photonixapp/photonix/master/docker/docker-compose.example.yml > docker-compose.yml

Make volume directory for photo data to be stored outside the container.

    mkdir -p data/photos

## Running

Bring up Docker Compose which will pull and run the required Docker images.

    docker compose up -d

The above command will run the service in the background. Instead, if you want to watch the logs (useful for debugging problems) you can use the following.

    docker compose up

A few seconds after starting you should be able to go to [http://localhost:8888/](http://localhost:8888/) in your browser.

When you first access Photonix it will guide you through the process of creating an admin user, password and your first library.

You can move some photos into the folder `data/photos` and they should get detected and imported immediately. Once you have finished trying out the system you can edit the volume in the `docker-compose.yml` file where it says `./data/photos` to mount wherever you usually keep photos. System database, thumbnails and other cache data is stored separately from the photos so shouldn't pollute the area. You are responsible for keeping your own backups in case of error.

You can add extra users and libraries but this needs to be done on the command-line right now so run this in a new terminal window. Replace `USERNAME` with your own username.

    docker compose run photonix python photonix/manage.py createsuperuser --username USERNAME --email example@example.com
    docker compose run photonix python photonix/manage.py create_library USERNAME "My Library"


## Running image analysis in a separate container (optional)

By default the main `photonix` container does everything, including image analysis. If analysis is competing with serving your photos — or you would like to offload it to a beefier machine — you can move all per-photo analysis into the dedicated `photonixapp/photonix-ml` sidecar image, built from the same codebase.

In your `docker-compose.yml` (both knobs are shown commented out in `docker-compose.example.yml`):

1. Add `CLASSIFICATION_DISABLED: 1` to the main `photonix` service's `environment` section so it runs no analysis workers at all.
2. Add a `photonix-ml` service using the `photonixapp/photonix-ml:latest` image, with the same Postgres and Redis environment variables and the same `/data` volume mounts (photos, processed RAW files, cache and models) as the main service.

The ML container picks classification jobs off the shared task queue directly rather than talking to the main container over HTTP. To run it on a different machine, give it network access to the same Postgres and Redis instances and a shared mount of the `/data` volumes (for example over NFS). The main container still owns database migrations and startup housekeeping; the ML container waits for migrations to be applied before starting, so start-up order does not matter.

One carve-out: when CLIP semantic search is enabled, encoding the *search query* text still runs in the main container's web process (a lightweight per-query operation); all per-photo image analysis moves to the sidecar.
