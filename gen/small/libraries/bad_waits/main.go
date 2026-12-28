// want: hangs

package main

import (
	"context"
	"os/signal"
	"strings"
	"syscall"
)

var flag bool
var ch = make(chan int)

type named struct{ name string }

func (n named) Name() string { return strings.ToUpper(n.name) }

func f() string { <-ch; return named{"a"}.Name() }
func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	<-ctx.Done()
	_ = f()
}
