// want: hangs

package main

import (
	"context"
	"os"
	"os/signal"
	"syscall"
	"text/template"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	t := template.Must(template.New("x").Funcs(template.FuncMap{"f": func() string { select {} }}).Parse("{{f}}"))
	<-ctx.Done()
	t.Execute(os.Stderr, nil)
}
