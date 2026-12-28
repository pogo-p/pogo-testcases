// want: hangs

package main

import (
	"context"
	"os/signal"
	"syscall"
)

type closer interface{ Close() }
type good struct{}
type bad struct{}

func (good) Close() {}
func (bad) Close()  { select {} }

type box struct{ c closer }

var kept closer
var sink any
var other closer = bad{}

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	<-ctx.Done()
	sink = bad{}
	if c, ok := sink.(closer); ok {
		c.Close()
	}
}
