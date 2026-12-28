// want: hangs

package main

import (
	"bufio"
	"context"
	"net"
	"os/signal"
	"syscall"
)

type stuck struct{}

func (stuck) Read([]byte) (int, error) { select {} }

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	l, err := net.Listen("tcp", ":0")
	if err != nil {
		return
	}
	c, _ := l.Accept()
	<-ctx.Done()
	bufio.NewReader(c).ReadString(10)
}
