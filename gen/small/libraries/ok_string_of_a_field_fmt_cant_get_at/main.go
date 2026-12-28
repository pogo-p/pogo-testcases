// want: exits

package main

import (
	"context"
	"fmt"
	"os"
	"os/signal"
	"syscall"
)

var few = len(os.Args) < 5

type s struct{}

func (s) String() string { select {} }
func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	<-ctx.Done()
	fmt.Println(struct{ a s }{})
}
