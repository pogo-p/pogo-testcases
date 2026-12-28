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

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	<-ctx.Done()
	f := func() { select {} }
	fmt.Printf("%p", f)
}
