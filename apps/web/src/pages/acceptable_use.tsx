import { Link } from "react-router-dom";
import { LegalPage } from "@/components/layout/LegalPage";
import { BUSINESS_IDENTITY } from "@/components/layout/business-identity";

/**
 * Acceptable Use Policy — draft template.
 *
 * Defines what users can and can't do on FluxVale. The catalog constraint
 * (curated open-source apps only, no arbitrary containers) significantly
 * reduces the abuse surface compared to a general-purpose VPS, but the policy
 * still needs to be explicit.
 *
 * Needs lawyer review before launch.
 */
export function AcceptableUsePage() {
  return (
    <LegalPage title="Acceptable Use Policy" lastUpdated="2026-07-23">
      <p>
        This Acceptable Use Policy (&ldquo;AUP&rdquo;) governs your use of the FluxVale platform at{" "}
        {BUSINESS_IDENTITY.websiteUrl} (the &ldquo;Service&rdquo;). It supplements our{" "}
        <Link to="/terms" className="text-primary hover:underline">
          Terms of Service
        </Link>{" "}
        and is incorporated by reference into them.
      </p>

      <section>
        <h2 className="text-xl font-semibold text-content mt-8 mb-3">1. Permitted use</h2>
        <p>
          FluxVale allows you to deploy and run curated open-source applications from our catalog
          for your personal or organizational use. You may use the Service to host applications such
          as note-taking tools, media servers for content you own, budget trackers, and similar
          self-hosted software.
        </p>
      </section>

      <section>
        <h2 className="text-xl font-semibold text-content mt-8 mb-3">2. Prohibited content</h2>
        <p>You agree not to store, host, or transmit the following on the Service:</p>
        <ul className="list-disc pl-6 space-y-1">
          <li>
            Copyrighted material that you do not have the right to use (see our{" "}
            <Link to="/dmca" className="text-primary hover:underline">
              DMCA Policy
            </Link>
            );
          </li>
          <li>
            Content that is illegal in your jurisdiction or the jurisdiction where the Service is
            operated;
          </li>
          <li>Malware, ransomware, spyware, or other malicious code;</li>
          <li>
            Content that promotes violence, harassment, hate speech, or the exploitation of minors;
          </li>
          <li>
            Child sexual abuse material (CSAM) of any kind &mdash; zero tolerance, immediate
            termination and report to authorities;
          </li>
          <li>Personal data of others collected without their consent.</li>
        </ul>
      </section>

      <section>
        <h2 className="text-xl font-semibold text-content mt-8 mb-3">3. Prohibited activities</h2>
        <p>You agree not to:</p>
        <ul className="list-disc pl-6 space-y-1">
          <li>
            Attempt to run workloads outside the curated catalog (e.g., custom containers, arbitrary
            Docker images, or scripts not provided by an approved application);
          </li>
          <li>
            Use the Service for cryptocurrency mining, Proof-of-Work computation, or other
            resource-intensive automated processes unrelated to the catalog applications;
          </li>
          <li>
            Send spam, unsolicited commercial email, or operate a botnet, spam relay, or DDoS
            command-and-control system through the Service;
          </li>
          <li>
            Attempt to gain unauthorized access to other users&rsquo; applications, the
            Service&rsquo;s infrastructure, or any system accessible from the Service;
          </li>
          <li>
            Attempt to exceed resource limits, bypass metering, or abuse the welcome credit system;
          </li>
          <li>
            Resell or sublicense access to your applications or account without our written consent.
          </li>
        </ul>
      </section>

      <section>
        <h2 className="text-xl font-semibold text-content mt-8 mb-3">4. User responsibility</h2>
        <p>
          You are solely responsible for all content you upload to or configure within applications
          running on the Service. This includes media files (e.g., ebooks, photos, videos), uploaded
          documents, and any data stored by the applications you deploy. You represent that you have
          the legal right to store and use all such content.
        </p>
      </section>

      <section>
        <h2 className="text-xl font-semibold text-content mt-8 mb-3">5. Enforcement</h2>
        <p>
          Violations of this AUP may result in one or more of the following actions, at our
          discretion:
        </p>
        <ul className="list-disc pl-6 space-y-1">
          <li>A written warning via email;</li>
          <li>Removal of the prohibited content or disabling of the relevant application;</li>
          <li>Temporary suspension of your account;</li>
          <li>
            Permanent account termination. Severe violations (CSAM, malware distribution, illegal
            content) result in immediate termination without warning and without refund.
          </li>
        </ul>
        <p className="mt-3">
          We report illegal activity to the relevant law enforcement authorities where required by
          law.
        </p>
      </section>

      <section>
        <h2 className="text-xl font-semibold text-content mt-8 mb-3">6. Reporting violations</h2>
        <p>
          To report a violation of this AUP, email{" "}
          <a
            href={`mailto:${BUSINESS_IDENTITY.abuseEmail}`}
            className="text-primary hover:underline"
          >
            {BUSINESS_IDENTITY.abuseEmail}
          </a>{" "}
          with a description of the violation, the application or account involved, and any
          supporting evidence. We aim to review reports within 2 business days.
        </p>
      </section>

      <section>
        <h2 className="text-xl font-semibold text-content mt-8 mb-3">7. Changes to this policy</h2>
        <p>
          We may update this Acceptable Use Policy from time to time. Material changes will be
          announced by email or a notice on the Service. Continued use after a change constitutes
          acceptance of the revised policy.
        </p>
      </section>

      <section>
        <h2 className="text-xl font-semibold text-content mt-8 mb-3">8. Contact</h2>
        <p>
          Operated by {BUSINESS_IDENTITY.operatorName}, {BUSINESS_IDENTITY.country}. Questions?{" "}
          <a
            href={`mailto:${BUSINESS_IDENTITY.contactEmail}`}
            className="text-primary hover:underline"
          >
            {BUSINESS_IDENTITY.contactEmail}
          </a>
          .
        </p>
      </section>
    </LegalPage>
  );
}
