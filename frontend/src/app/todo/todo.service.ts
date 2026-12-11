import { HttpClient } from '@angular/common/http';
import { Injectable, inject } from '@angular/core';
import { Observable } from 'rxjs';
import { Todo, TodoRequest } from './todo.model';

/** Spring Boot の /api/todos を呼び出すサービス（開発時は proxy.conf.json 経由で localhost:8080 へ転送） */
@Injectable({ providedIn: 'root' })
export class TodoService {
  private readonly http = inject(HttpClient);
  private readonly baseUrl = '/api/todos';

  list(): Observable<Todo[]> {
    return this.http.get<Todo[]>(this.baseUrl);
  }

  get(id: number): Observable<Todo> {
    return this.http.get<Todo>(`${this.baseUrl}/${id}`);
  }

  create(request: TodoRequest): Observable<Todo> {
    return this.http.post<Todo>(this.baseUrl, request);
  }

  update(id: number, request: TodoRequest): Observable<Todo> {
    return this.http.put<Todo>(`${this.baseUrl}/${id}`, request);
  }

  delete(id: number): Observable<void> {
    return this.http.delete<void>(`${this.baseUrl}/${id}`);
  }

  /**
   * 画像の URL。同じオリジン（開発時は proxy 経由）なので、<img src> にそのまま渡せばセッション Cookie 付きで読み込まれる。
   * 画像は id ごとに変わらないため、ブラウザのキャッシュも効く。
   */
  imageUrl(todoId: number, imageId: number): string {
    return `${this.baseUrl}/${todoId}/images/${imageId}`;
  }
}
