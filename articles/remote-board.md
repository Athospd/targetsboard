# A board on another machine

A long pipeline often runs somewhere else: a server, a cloud machine, an
HPC login node. The board can run there too, next to the pipeline, and
you open it in your own browser. It reads the store where it is, so it
has to run on the machine that holds the store.

## Keep it private: an SSH tunnel

The board has no login, and it can run and invalidate targets. So it
listens on `127.0.0.1` by default, where only the machine itself can
reach it, and that’s where it should stay. To open it from your laptop,
forward its port over SSH.

On the remote machine, in the project’s folder, start the board without
a browser:

``` r

app <- targetsboard::tar_board(port = 8765, browse = FALSE)
```

[`tar_board()`](https://athospd.github.io/targetsboard/reference/tar_board.md)
runs the board in a background process and returns it, so the R session
that started it has to stay open: in a terminal multiplexer such as
`tmux` or `screen`, it survives your SSH connection closing.

On your laptop, open a tunnel to that port:

``` bash
ssh -N -L 8765:127.0.0.1:8765 you@remote-machine
```

and browse to <http://127.0.0.1:8765>. Your browser talks to your own
port 8765, and SSH carries it to the board.

Editors that work over SSH, such as VS Code’s and Positron’s remote
sessions, can forward the port for you: forward 8765 from their Ports
view instead of running `ssh -L`.

## In the foreground, as a script

On a server you may rather run the board as a process of its own, for
example from a job scheduler or a service.
[`tar_board_app()`](https://athospd.github.io/targetsboard/reference/tar_board.md)
gives the same board as a Shiny app, to run in the foreground:

``` r

shiny::runApp(targetsboard::tar_board_app(), port = 8765, launch.browser = FALSE)
```

[`tar_board_app()`](https://athospd.github.io/targetsboard/reference/tar_board.md)
takes the same `script`, `store`, `project` and `targets_only` as
[`tar_board()`](https://athospd.github.io/targetsboard/reference/tar_board.md).

## What changes on another machine

- **Open in editor** is offered only when the board’s R session runs
  inside RStudio, Positron or VS Code. Started from a plain terminal or
  a script, the board leaves it out.
- Runs started from the board run on the remote machine, as `tar_make()`
  there would; their log is the board’s Log tab.
- The board’s files are written where the store is: its layout and
  settings in `<store>/user/`, the rest in the remote session’s
  temporary folder ([What the board runs and
  writes](https://athospd.github.io/targetsboard/articles/what-the-board-does.md)).
- The browser keeps its own settings (the theme, dark mode, the legend)
  per address: the same port each time keeps them.

## Not on a shared network

`tar_board(host = "0.0.0.0")` would make the board reachable by anyone
who can reach the machine, with no login, and they could run your
pipeline. Use a tunnel instead. If the board must be shared, put it
behind something that authenticates people first, such as a reverse
proxy with a login.
