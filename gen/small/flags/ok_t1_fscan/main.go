// want: exits

package main

import (
	"bufio"
	"context"
	"fmt"
	"os/signal"
	"strings"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	var s string
	fmt.Fscanln(strings.NewReader("x"), &s)
	fmt.Fscan(bufio.NewReader(strings.NewReader("x")), &s)
	<-ctx.Done()
}
