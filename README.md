# PIPEBREAK AutoLISP

**English** | [Türkçe](README-TR.md)

Break a pipe drawn with two edges and add S shaped break symbols in AutoCAD.

## Features

* Breaks both pipe edges in a single command
* Works with `LINE` and `LWPOLYLINE` objects, also mixed
* Adds a break symbol to an existing pipe end without changing the lines
* Highlights the selected objects
* Default gap, custom gap or removal of one pipe end
* Draws the break symbol at every cut end
* Symbol takes its layer and color from the first selected object
* A single undo reverts all changes

## Requirements

* AutoCAD 2015 or later with AutoLISP support

## Installation

1. Download `PIPEBREAK.lsp`.
2. In AutoCAD, run `APPLOAD` and load the file.
3. To load it in every session, add the file to the **Startup Suite** in the `APPLOAD` dialog.

## Usage

| Command | Alias | Purpose |
| --- | --- | --- |
| `PIPEBREAK` | `PBR` | Break a pipe and draw break symbols |
| `PIPEEND` | `PBE` | Draw a break symbol on an existing pipe end |

### PIPEBREAK

1. Select the first pipe line at the point where the pipe should break.
2. Select the second pipe line.
3. Specify the second break point:

| Input | Result |
| --- | --- |
| Enter | Gap of half the pipe width, centered on the first pick |
| Point on the pipe | The part between the two points is removed |
| Point beyond a pipe end | That end of the pipe is removed |

### PIPEEND

1. Select the first pipe line near the end that needs a symbol.
2. Select the second pipe line.

The closed half of the symbol is placed on the side of the first selected line. Both lines must end at the same position.

## Settings

Edit these values at the top of `PIPEBREAK.lsp`.

| Variable | Default | Description |
| --- | --- | --- |
| `pbr:bulge` | `0.4` | Arc depth of the break symbol |
| `pbr:gap` | `0.5` | Default gap as a ratio of the pipe width |

## Limitations

* Works with `LINE` and straight `LWPOLYLINE` segments only
* Arc segments and closed polylines are not supported
* A gap cannot cross a polyline corner
* The two edges must be parallel and belong to separate objects
* The edges must be parallel to the WCS XY plane
* Objects on locked layers cannot be selected

## License

[MIT](LICENSE)

## Author

**Mesut Akcan**

* Email: makcan@gmail.com
* Blog: [mesutakcan.blogspot.com](https://mesutakcan.blogspot.com)
* YouTube: [@mesutakcan](https://www.youtube.com/@mesutakcan)
* GitHub: [mesutakcan](https://github.com/mesutakcan)
