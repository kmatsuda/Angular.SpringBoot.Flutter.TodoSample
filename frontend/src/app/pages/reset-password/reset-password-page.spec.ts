import { TestBed } from '@angular/core/testing';
import { provideHttpClient } from '@angular/common/http';
import { HttpTestingController, provideHttpClientTesting } from '@angular/common/http/testing';
import { provideRouter, Router } from '@angular/router';
import { ResetPasswordPage } from './reset-password-page';

describe('ResetPasswordPage', () => {
  let httpMock: HttpTestingController;

  beforeEach(async () => {
    await TestBed.configureTestingModule({
      imports: [ResetPasswordPage],
      providers: [provideHttpClient(), provideHttpClientTesting(), provideRouter([])],
    }).compileComponents();
    httpMock = TestBed.inject(HttpTestingController);
  });

  afterEach(() => httpMock.verify());

  async function open(token: string) {
    const fixture = TestBed.createComponent(ResetPasswordPage);
    fixture.componentRef.setInput('token', token);
    fixture.detectChanges();
    httpMock.expectOne(`/api/auth/password-reset/${token}`).flush({ email: 'taro@example.com' });
    await fixture.whenStable();
    fixture.detectChanges();
    return fixture;
  }

  function type(el: HTMLElement, selector: string, value: string) {
    const input = el.querySelector<HTMLInputElement>(selector)!;
    input.value = value;
    input.dispatchEvent(new Event('input'));
    input.dispatchEvent(new Event('blur'));
  }

  it('shows the email of the reset URL', async () => {
    const fixture = await open('xyz');
    expect((fixture.nativeElement as HTMLElement).textContent).toContain('taro@example.com');
  });

  it('rejects mismatched passwords without calling the API', async () => {
    const fixture = await open('xyz');
    const el = fixture.nativeElement as HTMLElement;
    type(el, 'input[formControlName=password]', 'password1');
    type(el, 'input[formControlName=passwordConfirm]', 'password2');
    el.querySelector('form')!.dispatchEvent(new Event('submit'));
    fixture.detectChanges();

    expect(el.textContent).toContain('パスワードと確認用パスワードが一致しません');
    httpMock.expectNone('/api/auth/password-reset');
  });

  it('resets the password and moves to the TODO page', async () => {
    const fixture = await open('xyz');
    const router = TestBed.inject(Router);
    const navigate = vi.spyOn(router, 'navigate').mockResolvedValue(true);
    const el = fixture.nativeElement as HTMLElement;
    type(el, 'input[formControlName=password]', 'reset1234');
    type(el, 'input[formControlName=passwordConfirm]', 'reset1234');
    el.querySelector('form')!.dispatchEvent(new Event('submit'));

    const req = httpMock.expectOne('/api/auth/password-reset');
    expect(req.request.body).toEqual({ token: 'xyz', password: 'reset1234', passwordConfirm: 'reset1234' });
    req.flush({ id: 1, email: 'taro@example.com' });
    expect(navigate).toHaveBeenCalledWith(['/todos']);
  });
});
