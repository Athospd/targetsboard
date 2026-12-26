# Pipelines with cloud storage

targets can keep values, and even its metadata, in an AWS or Google
Cloud bucket ([the manual’s
chapter](https://books.ropensci.org/targets/cloud-storage.html)). The
board works with such a pipeline, but reading from a bucket costs time
and maybe money, and needs credentials. So the board never downloads a
value on its own: it says what is there, and reads it only when you ask.
To tell what is outdated, targets checks the bucket when the board
refreshes, which needs your credentials.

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

Profile (in the Value pane’s Debug section) loads a target’s inputs, so
it doesn’t run a target with such a file among them: copy its code
instead. A branch’s **Inputs** section shows the code that reads an
input in the bucket, and doesn’t download it.

The graph and the Metadata tab come from your script and the local
metadata, as with any pipeline. The statuses also need the bucket:
targets checks that each value is still there, without downloading it.

## Your own storage: `tar_repository_cas()`

[`tar_repository_cas()`](https://docs.ropensci.org/targets/reference/tar_repository_cas.html)
keeps values wherever its R code puts them (a content-addressable
storage system, CAS), such as a service targets has no backend for. The
board can’t tell where that is, so it treats such a value as one that
may be remote:

- its Value pane asks before reading it. Reading runs the CAS’s own R
  code, so the question is whether you trust the store, and it says that
  reading may download the value too. One answer covers both for that
  value; the store then stays trusted for the session, and the next
  value asks only about its download. With the `TAR_ASK` environment
  variable set to `"false"`, targets doesn’t ask about trust, and the
  board asks only about the download;
- if the read fails, the pane says why, with the CAS’s own error;
- Settings names the repository “custom (CAS)”: targets keeps it as its
  encoded code, hundreds of characters long.

`tar_repository_cas_local()` keeps values in a folder. The board
recognises it, “CAS (local)”, and asks only about trust: nothing is
downloaded.

targets runs the CAS’s `exists` function when the board refreshes, to
tell what is outdated, as it does in your console.

A **file** target in any CAS, that one too, is never read by the board,
as in the cloud: `tar_read()` writes the stored file over the one in
your project, with any edits you made since. The pane gives the code to
run.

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
Values in a CAS are left out too, as reading them runs custom code: the
dialog counts them as “read by custom code, never included”.
