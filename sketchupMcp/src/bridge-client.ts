// JSON-RPC client for the Agent Bridge extension: one JSON object per line
// over TCP. Knows nothing about MCP.
//
// The connection is opened on the first call, reused while it lives and
// reopened by the next call after it drops (e.g. SketchUp was restarted).

import net from 'node:net';

/** SketchUp could not be reached, or the connection dropped mid-call. */
export class BridgeUnavailableError extends Error {
  override name = 'BridgeUnavailableError';
}

/** SketchUp did not answer in time. */
export class BridgeTimeoutError extends Error {
  override name = 'BridgeTimeoutError';
}

/** SketchUp answered with a JSON-RPC error. */
export class BridgeRpcError extends Error {
  override name = 'BridgeRpcError';

  constructor(
    message: string,
    readonly code: number,
    readonly data?: unknown,
  ) {
    super(message);
  }
}

export interface BridgeClientOptions {
  port: number;
  timeoutMs: number;
  host?: string;
}

interface PendingCall {
  resolve: (result: unknown) => void;
  reject: (error: Error) => void;
  timer: NodeJS.Timeout;
}

interface RpcResponse {
  id?: unknown;
  result?: unknown;
  error?: { code: number; message: string; data?: unknown };
}

export class BridgeClient {
  readonly host: string;
  readonly port: number;
  private readonly timeoutMs: number;
  private socket: net.Socket | null = null;
  private connecting: Promise<net.Socket> | null = null;
  private readonly pending = new Map<number, PendingCall>();
  private partialLine: string[] = [];
  private nextId = 1;

  constructor(options: BridgeClientOptions) {
    this.host = options.host ?? '127.0.0.1';
    this.port = options.port;
    this.timeoutMs = options.timeoutMs;
  }

  async call(method: string, params: Record<string, unknown>): Promise<unknown> {
    const socket = await this.connect();
    const id = this.nextId++;
    return new Promise((resolve, reject) => {
      const timer = setTimeout(() => {
        // A late answer for this id is ignored by onLine.
        this.pending.delete(id);
        reject(new BridgeTimeoutError(`SketchUp did not answer "${method}" within ${this.timeoutMs} ms`));
      }, this.timeoutMs);
      this.pending.set(id, { resolve, reject, timer });
      socket.write(`${JSON.stringify({ jsonrpc: '2.0', id, method, params })}\n`);
    });
  }

  close(): void {
    if (this.socket) this.disconnect(this.socket, new BridgeUnavailableError('The client was closed'));
  }

  private connect(): Promise<net.Socket> {
    if (this.socket) return Promise.resolve(this.socket);
    this.connecting ??= this.open().finally(() => {
      this.connecting = null;
    });
    return this.connecting;
  }

  private open(): Promise<net.Socket> {
    return new Promise((resolve, reject) => {
      const socket = net.connect({ host: this.host, port: this.port });
      const failToConnect = (error: Error) => {
        reject(new BridgeUnavailableError(`Cannot connect to ${this.host}:${this.port} (${error.message})`));
      };
      socket.once('error', failToConnect);
      socket.once('connect', () => {
        socket.off('error', failToConnect);
        socket.setEncoding('utf8'); // decodes multi-byte characters split across chunks
        socket.setNoDelay(true);
        socket.unref(); // an idle connection must not keep the process alive
        socket.on('data', (chunk: string) => this.onData(chunk));
        socket.on('error', (error) => this.disconnect(socket, new BridgeUnavailableError(error.message)));
        socket.on('close', () => this.disconnect(socket, new BridgeUnavailableError('SketchUp closed the connection')));
        this.socket = socket;
        this.partialLine = [];
        resolve(socket);
      });
    });
  }

  // Responses can be megabytes long (captures) and arrive in many chunks:
  // keep the pieces of the current line and join them once it ends.
  private onData(chunk: string): void {
    let start = 0;
    let newline = chunk.indexOf('\n', start);
    while (newline >= 0) {
      this.partialLine.push(chunk.slice(start, newline));
      const line = this.partialLine.join('');
      this.partialLine = [];
      if (line.trim() !== '') this.onLine(line);
      start = newline + 1;
      newline = chunk.indexOf('\n', start);
    }
    if (start < chunk.length) this.partialLine.push(chunk.slice(start));
  }

  private onLine(line: string): void {
    let response: RpcResponse;
    try {
      response = JSON.parse(line) as RpcResponse;
    } catch {
      console.error('[sketchup-mcp] ignoring a line from SketchUp that is not JSON');
      return;
    }
    if (typeof response.id !== 'number') {
      if (response.error) console.error(`[sketchup-mcp] SketchUp reported: ${response.error.message}`);
      return;
    }
    const call = this.pending.get(response.id);
    if (!call) return; // answered after its timeout
    this.pending.delete(response.id);
    clearTimeout(call.timer);
    if (response.error) {
      call.reject(new BridgeRpcError(response.error.message, response.error.code, response.error.data));
    } else {
      call.resolve(response.result);
    }
  }

  // Fails every pending call. Events from an older socket are ignored once
  // a newer connection exists.
  private disconnect(socket: net.Socket, reason: Error): void {
    if (this.socket !== socket) return;
    this.socket = null;
    this.partialLine = [];
    socket.destroy();
    for (const call of this.pending.values()) {
      clearTimeout(call.timer);
      call.reject(reason);
    }
    this.pending.clear();
  }
}
