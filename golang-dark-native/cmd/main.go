package main

import (
	"embed"
	"io/fs"
	"log"
	"net/http"
	"os"
	"os/signal"
	"path"
	"strings"
	"syscall"

	"github.com/i2y/dark"
)

// The Expo Metro export is copied here before building. Regenerate it with
// `go generate ./cmd` (or let the Nix build provide it).
//
//go:generate sh -c "cd .. && npm --prefix native run export:web && rm -rf cmd/native-dist && cp -r native/dist cmd/native-dist"
//go:embed all:native-dist
var nativeDist embed.FS

func main() {
	app, err := dark.New(
		dark.WithDevMode(true),
		dark.WithTemplateDir("views"),
		dark.WithLayout("layouts/default.tsx"),
		dark.WithNotFoundComponent("errors/404.tsx"),
	)
	if err != nil {
		log.Fatal(err)
	}
	defer app.Close()

	app.Use(dark.Logger())
	app.Use(dark.Recover())

	// The Expo web export is a plain Metro bundle (no SSR). Serve it as an SPA
	// under /native/ while the dark routes below keep doing SSR.
	nativeFS, err := fs.Sub(nativeDist, "native-dist")
	if err != nil {
		log.Fatal(err)
	}
	app.Use(nativeBundle(nativeFS))

	app.Static("/static/", "public")

	app.Get("/", dark.Route{
		Component: "pages/home.tsx",
		Loader: func(ctx dark.Context) (any, error) {
			ctx.SetTitle("Home")
			return nil, nil
		},
	})
	app.Get("/about", dark.Route{
		Component: "pages/about.tsx",
		Loader: func(ctx dark.Context) (any, error) {
			ctx.SetTitle("About")
			return nil, nil
		},
	})
	app.Get("/posts/{id}", dark.Route{
		Component: "pages/post.tsx",
		Loader: func(ctx dark.Context) (any, error) {
			id := ctx.Param("id")
			ctx.SetTitle("Post " + id)
			return map[string]any{"id": id}, nil
		},
	})

	// Exit when the terminal is closed (SIGHUP) or on interrupt/terminate.
	sig := make(chan os.Signal, 1)
	signal.Notify(sig, os.Interrupt, syscall.SIGTERM, syscall.SIGHUP)
	go func() {
		<-sig
		os.Exit(0)
	}()

	log.Println("listening on http://localhost:3000")
	log.Fatal(http.ListenAndServe(":3000", app.MustHandler()))
}

// nativeBundle serves the Expo web export from dir under /native/. Unknown
// paths fall back to index.html so Expo Router can handle client-side routes.
func nativeBundle(root fs.FS) dark.MiddlewareFunc {
	files := http.FileServerFS(root)

	return func(next http.Handler) http.Handler {
		return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			if r.URL.Path != "/native" && !strings.HasPrefix(r.URL.Path, "/native/") {
				next.ServeHTTP(w, r)
				return
			}

			rel := strings.TrimPrefix(strings.TrimPrefix(r.URL.Path, "/native"), "/")
			file := strings.TrimPrefix(path.Clean("/"+rel), "/")

			if file != "" {
				if info, err := fs.Stat(root, file); err == nil && !info.IsDir() {
					r = r.Clone(r.Context())
					r.URL.Path = "/" + file
					files.ServeHTTP(w, r)
					return
				}
			}

			// SPA fallback: let Expo Router resolve the path in the browser.
			index, err := fs.ReadFile(root, "index.html")
			if err != nil {
				http.NotFound(w, r)
				return
			}
			w.Header().Set("Content-Type", "text/html; charset=utf-8")
			_, _ = w.Write(index)
		})
	}
}
