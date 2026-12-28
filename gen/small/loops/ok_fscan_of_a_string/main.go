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

var done bool

func spin() int {
	n := 0
	for !done {
		n++
	}
	return n
}

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	var s string
	<-ctx.Done()
	_, _ = fmt.Fscan(bufio.NewReader(strings.NewReader("x")), &s)
}
