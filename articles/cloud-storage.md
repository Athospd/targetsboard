# Pipelines with cloud storage

targets can keep values, and even its metadata, in an AWS or Google
Cloud bucket ([the manual’s
chapter](https://books.ropensci.org/targets/cloud-storage.html)). The
board works with such a pipeline, but reading from a bucket costs time
and maybe money, and needs credentials. So the board never reads the
bucket on its own: it says what is there, and reads only when you ask.

## Values in the cloud

A target with `repository = "aws"` or `"gcp"` keeps its value in the
bucket. Its Value pane doesn’t read it straight away. It says the value
is stored in the cloud, with its size, and offers **Download and
preview**:

- the value is downloaded to a temporary file, never into the project,
  and shown as any other value;
- the download needs the provider’s R package (paws for AWS,
  `googleCloudStorageR` for Google Cloud) and your credentials, in the
  session the board runs in;
- if it fails, the pane says why.

A cloud **file** target (`format = "file"` with a cloud repository) is
different: targets downloads it over its own path in the project, so the
board doesn’t. Its pane gives the `tar_read()` to run in the console,
which downloads it there.

The graph, the statuses and the Metadata tab come from the local
metadata, as with any pipeline. Only the values live in the bucket.

## Metadata in the cloud

With `repository_meta = "aws"` or `"gcp"` (in `tar_option_set()`),
targets uploads its metadata to the bucket too, and other machines
download it with
[`targets::tar_meta_download()`](https://docs.ropensci.org/targets/reference/tar_meta_download.html).
On such a pipeline, a notice above the graph names the repository,
bucket and prefix, and says the board shows the local copy, which may be
behind.

- The notice’s button runs `tar_meta_download()`, after a dialog that
  says it reads the bucket and replaces the local copy. The board then
  draws the graph again from the new metadata.
- The board never downloads the metadata on its own.
- A project that hasn’t run here yet has no local metadata: the board
  shows its targets as new, without targets’ “Did you remember to run
  tar_meta_download()?” message.

During a run, targets uploads the metadata every `seconds_meta_upload`
seconds; the Script tab lists that setting with the run’s others.

## Exporting a board

[`tar_board_export()`](https://athospd.github.io/targetsboard/reference/tar_board_export.md)
and the **Export** button leave cloud values out of the page, which is
made from what’s on your disk: the Export dialog counts them (“in the
cloud, never included”), and each one’s pane in the page says “Stored in
the cloud: not included.” ([Sharing the
board](https://athospd.github.io/targetsboard/articles/sharing.md)).
