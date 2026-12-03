import jenkins.model.Jenkins
import org.jenkinsci.plugins.workflow.cps.CpsFlowDefinition
import org.jenkinsci.plugins.workflow.job.WorkflowJob

def jenkinsfile = new File('/lab-src/Jenkinsfile')
if (!jenkinsfile.isFile()) {
    println('Lab Jenkinsfile is not mounted at /lab-src/Jenkinsfile; pipeline job was not seeded.')
    return
}

def jobName = 'status-api-pipeline'
def job = Jenkins.instance.getItem(jobName)
if (job == null) {
    job = Jenkins.instance.createProject(WorkflowJob, jobName)
}

job.description = 'Build and test status-api, configure the lab hosts with Ansible, deploy the jar, and smoke-test /health.'
// true = Groovy sandbox. The Jenkinsfile uses ordinary pipeline steps, which are approved.
job.definition = new CpsFlowDefinition(jenkinsfile.text, true)
job.save()
println("Seeded ${jobName} from /lab-src/Jenkinsfile")
