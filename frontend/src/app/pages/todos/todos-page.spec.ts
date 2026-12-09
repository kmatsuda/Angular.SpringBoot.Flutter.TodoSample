import { TestBed } from '@angular/core/testing';
import { provideHttpClient } from '@angular/common/http';
import { HttpTestingController, provideHttpClientTesting } from '@angular/common/http/testing';
import { TodosPage } from './todos-page';

describe('TodosPage', () => {
  let httpMock: HttpTestingController;

  beforeEach(async () => {
    await TestBed.configureTestingModule({
      imports: [TodosPage],
      providers: [provideHttpClient(), provideHttpClientTesting()],
    }).compileComponents();
    httpMock = TestBed.inject(HttpTestingController);
  });

  afterEach(() => httpMock.verify());

  it('should load and render todos', async () => {
    const fixture = TestBed.createComponent(TodosPage);
    fixture.detectChanges();

    httpMock.expectOne('/api/todos').flush([
      { id: 1, title: 'Test todo', description: null, completed: false, createdAt: '2026-01-01T00:00:00', updatedAt: '2026-01-01T00:00:00' },
    ]);
    await fixture.whenStable();

    const compiled = fixture.nativeElement as HTMLElement;
    expect(compiled.querySelector('h1')?.textContent).toContain('TODO 管理');
    expect(compiled.querySelector('td.title')?.textContent).toContain('Test todo');
  });
});
